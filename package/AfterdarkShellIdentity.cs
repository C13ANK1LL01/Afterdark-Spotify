using System;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;

public static class AfterdarkShellIdentity {
    [StructLayout(LayoutKind.Sequential)]
    public struct PropertyKey {
        public Guid format;
        public uint id;
        public PropertyKey(uint value) { format=new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"); id=value; }
    }
    [StructLayout(LayoutKind.Explicit,Size=24)]
    public struct PropVariant {
        [FieldOffset(0)] public ushort kind;
        [FieldOffset(8)] public IntPtr ptr;
    }
    [ComImport,Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"),InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IPropertyStore {
        void GetCount(out uint count);
        void GetAt(uint i,out PropertyKey key);
        void GetValue(ref PropertyKey key,out PropVariant value);
        void SetValue(ref PropertyKey key,ref PropVariant value);
        void Commit();
    }
    [DllImport("propsys.dll",CharSet=CharSet.Unicode)]
    static extern int InitPropVariantFromString(string value,out PropVariant pv);
    [DllImport("ole32.dll")]
    static extern int PropVariantClear(ref PropVariant pv);
    [DllImport("shell32.dll")]
    static extern int SHGetPropertyStoreForWindow(IntPtr hwnd,ref Guid iid,[MarshalAs(UnmanagedType.Interface)]out IPropertyStore store);
    static string AppId(string edition) { return "Afterdark.Spotify."+edition; }
    static void Set(IPropertyStore store,uint id,string value) {
        PropertyKey key=new PropertyKey(id);PropVariant pv;
        if(String.IsNullOrEmpty(value)){pv=new PropVariant();}
        else Marshal.ThrowExceptionForHR(InitPropVariantFromString(value,out pv));
        try{store.SetValue(ref key,ref pv);}finally{PropVariantClear(ref pv);}
    }
    static string Get(IPropertyStore store,uint id) {
        PropertyKey key=new PropertyKey(id);PropVariant pv;store.GetValue(ref key,out pv);
        try{return pv.kind==31?Marshal.PtrToStringUni(pv.ptr):null;}finally{PropVariantClear(ref pv);}
    }
    static object OpenLink(string path) {
        object link=Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("00021401-0000-0000-C000-000000000046")));
        try{((IPersistFile)link).Load(path,2);return link;}catch{Marshal.FinalReleaseComObject(link);throw;}
    }
    public static string ShortcutId(string path) {
        object link=OpenLink(path);try{return Get((IPropertyStore)link,5);}finally{Marshal.FinalReleaseComObject(link);}
    }
    public static void TagShortcut(string path,string identity) {
        object link=OpenLink(path);
        try{var store=(IPropertyStore)link;Set(store,5,identity);store.Commit();((IPersistFile)link).Save(path,true);}
        finally{Marshal.FinalReleaseComObject(link);}
        if((ShortcutId(path)??"")!=(identity??""))throw new InvalidOperationException("Windows shortcut application ID did not persist.");
    }
    public static bool TagWindow(IntPtr hwnd,string identity,string command,string display,string icon) {
        Guid iid=typeof(IPropertyStore).GUID;IPropertyStore store;
        Marshal.ThrowExceptionForHR(SHGetPropertyStoreForWindow(hwnd,ref iid,out store));
        try{
            Set(store,2,command);Set(store,3,icon+",0");Set(store,4,display);
            Set(store,5,identity);
            return Get(store,5)==identity&&Get(store,3)==icon+",0";
        }finally{Marshal.FinalReleaseComObject(store);}
    }
}
