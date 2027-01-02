using System;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Runtime.InteropServices;
using System.Collections.Generic;

// Current-user, session-only loopback bridge. No music, credentials, commands
// supplied by the caller, network outside localhost, or background service.
internal static class IconBridge {
    static string root, token, version, edition;
    static int port;
    static readonly HashSet<string> Origins = new HashSet<string>(StringComparer.Ordinal) {
        "https://xpui.app.spotify.com", "https://open.spotify.com", "https://spotify.com"
    };
    static string Read(string name) { return File.ReadAllText(Path.Combine(root,name)).Trim(); }
    static string Selected() {
        try { string id=Read("shortcut-icon.txt"); if(ValidId(id)) return id; } catch {}
        return "221";
    }
    static bool ValidId(string id) {
        if(Regex.IsMatch(id??"", @"\Aico[a-f0-9]{64}\z"))return File.Exists(Path.Combine(root,"ImportedIcons",id+".ico"));
        int x; return Regex.IsMatch(id ?? "", @"\A[0-9]{3}\z") && Int32.TryParse(id,out x) && x>=1 && x<=250;
    }
    static bool EqualToken(string value) {
        if (value==null || value.Length!=token.Length) return false;
        int diff=0; for(int i=0;i<token.Length;i++) diff |= token[i]^value[i]; return diff==0;
    }
    static bool SpotifyRunning() {
        foreach(var p in Process.GetProcessesByName("Spotify")) {
            using(p) { try { if(p.SessionId==Process.GetCurrentProcess().SessionId) return true; } catch {} }
        } return false;
    }
    static void Reply(NetworkStream stream,int status,string origin,string body) {
        byte[] bytes=Encoding.UTF8.GetBytes(body);
        string h="HTTP/1.1 "+status+" "+(status==200?"OK":status==204?"No Content":"Error")+"\r\nConnection: close\r\nCache-Control: no-store\r\nContent-Type: application/json\r\nContent-Length: "+bytes.Length+"\r\n";
        if(origin!=null && Origins.Contains(origin)) h+="Access-Control-Allow-Origin: "+origin+"\r\nVary: Origin\r\nAccess-Control-Allow-Methods: GET, POST, OPTIONS\r\nAccess-Control-Allow-Headers: X-Afterdark-Token\r\nAccess-Control-Allow-Private-Network: true\r\n";
        byte[] header=Encoding.ASCII.GetBytes(h+"\r\n");stream.Write(header,0,header.Length);stream.Write(bytes,0,bytes.Length);
    }
    static bool Apply(string id) {
        string ps=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows),"System32","WindowsPowerShell","v1.0","powershell.exe");
        var si=new ProcessStartInfo(ps,"-NoLogo -NoProfile -NonInteractive -STA -ExecutionPolicy Bypass -File \""+Path.Combine(root,"Apply-Icon-Direct.ps1")+"\" -IconId "+id);
        si.UseShellExecute=false;si.CreateNoWindow=true;si.WorkingDirectory=root;
        using(var p=Process.Start(si)) { if(!p.WaitForExit(20000)) return false; return p.ExitCode==0 && Selected()==id; }
    }
    static Process RunScript(string file,string args) {
        string ps=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows),"System32","WindowsPowerShell","v1.0","powershell.exe");
        var si=new ProcessStartInfo(ps,"-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \""+Path.Combine(root,file)+"\" "+args);
        si.UseShellExecute=false;si.CreateNoWindow=true;si.WorkingDirectory=root;
        return Process.Start(si);
    }
    static string UpdateStatus() {
        string last="";
        try { var log=File.ReadAllLines(Path.Combine(root,"update.log")); if(log.Length>0) last=log[log.Length-1]; } catch {}
        bool on=!File.Exists(Path.Combine(root,"auto-update-disabled.txt"));
        last=Regex.Replace(last,@"[^A-Za-z0-9 .,:;()'/_-]"," ");
        string installed=version;
        try { installed=Read("installed-version.txt"); } catch {}
        if(!Regex.IsMatch(installed,@"\A[0-9.]+\z")) installed=version;
        return "{\"ok\":true,\"version\":\""+version+"\",\"installed\":\""+installed+"\",\"enabled\":"+(on?"true":"false")+",\"last\":\""+last+"\"}";
    }
    static bool Update(string action) {
        if(action!="check"&&action!="on"&&action!="off")return false;
        // A check runs on its own, because installing an update closes this helper.
        if(action=="check") { using(RunScript("AutoUpdate.ps1","-Interactive")) {} return true; }
        using(var p=RunScript("UpdateTask.ps1","-Mode "+(action=="on"?"Enable":"Disable"))) { return p.WaitForExit(20000) && p.ExitCode==0; }
    }
    [DllImport("user32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
    static extern IntPtr LoadImage(IntPtr instance,string file,uint type,int cx,int cy,uint flags);
    [DllImport("user32.dll",SetLastError=true)]
    static extern IntPtr SendMessageTimeout(IntPtr hwnd,uint msg,UIntPtr wParam,IntPtr lParam,uint flags,uint milliseconds,out UIntPtr result);
    static readonly Dictionary<string,IntPtr[]> icons=new Dictionary<string,IntPtr[]>();
    static IntPtr previousWindow;
    static string previousId;
    static DateTime nextRefresh;
    static string Owner {get{return Path.Combine(root,"..","active-icon-edition.txt");}}
    static void Refresh() {
        try {
            if(!File.Exists(Path.Combine(root,"spotify-taskbar-id.txt")) || File.ReadAllText(Owner).Trim()!=edition)return;
            ApplyWindowIcon(Selected());
        } catch(IOException){} catch(UnauthorizedAccessException){}
    }
    static bool ApplyWindowIcon(string id) {
        string path=id.StartsWith("ico")?Path.Combine(root,"ImportedIcons",id+".ico"):Path.Combine(root,"extension","icons","scene-logo-v3",id+".ico");
        IntPtr[] pair;
        if(!icons.TryGetValue(id,out pair)){
        var large=LoadImage(IntPtr.Zero,path,1,32,32,0x10);var tiny=LoadImage(IntPtr.Zero,path,1,16,16,0x10);
        if(large==IntPtr.Zero || tiny==IntPtr.Zero)return false;
        pair=new IntPtr[]{large,tiny};icons[id]=pair;
        }
        var big=pair[0];var small=pair[1];
        bool changed=false;
        string a=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),"Spotify","Spotify.exe");
        string b=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Spotify","Spotify.exe");
        foreach(var p in Process.GetProcessesByName("Spotify")) using(p) {
            try{
                var exe=p.MainModule.FileName;
                if(p.SessionId!=Process.GetCurrentProcess().SessionId || (!String.Equals(exe,a,StringComparison.OrdinalIgnoreCase)&&!String.Equals(exe,b,StringComparison.OrdinalIgnoreCase))) continue;
                var hwnd=p.MainWindowHandle;if(hwnd==IntPtr.Zero)continue;
                UIntPtr result;
                if(hwnd==previousWindow && id==previousId && DateTime.UtcNow<nextRefresh &&
                   SendMessageTimeout(hwnd,0x7f,new UIntPtr(1),IntPtr.Zero,2,200,out result)!=IntPtr.Zero &&
                   result.ToUInt64()==unchecked((ulong)big.ToInt64())){changed=true;continue;}
                previousWindow=hwnd;previousId=id;nextRefresh=DateTime.UtcNow.AddSeconds(45);
                var r1=SendMessageTimeout(hwnd,0x80,new UIntPtr(1),big,2,500,out result);
                var r2=SendMessageTimeout(hwnd,0x80,new UIntPtr(0),small,2,500,out result);
                string identity=Read("spotify-taskbar-id.txt");
                string ps=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows),"System32","WindowsPowerShell","v1.0","powershell.exe");
                string launch="\""+ps+"\" -NoLogo -NoProfile -WindowStyle Hidden -STA -ExecutionPolicy Bypass -File \""+Path.Combine(root,"Launch-Native.ps1")+"\"";
                bool tagged=identity.Length>0&&identity.Length<=128&&AfterdarkShellIdentity.TagWindow(hwnd,identity,launch,edition=="Gaming"?"Afterdark Spotify Gaming Edition":"Afterdark Spotify",path);
                changed |= tagged && r1!=IntPtr.Zero && r2!=IntPtr.Zero;
            } catch {}
        }
        return changed;
    }
    static void Handle(TcpClient client) {
        using(client) using(var s=client.GetStream()) {
            client.ReceiveTimeout=2500;client.SendTimeout=2500;
            try {
                var header=new StringBuilder();int c;
                while(header.Length<8192 && (c=s.ReadByte())!=-1){header.Append((char)c);if(header.Length>=4 && header.ToString(header.Length-4,4)=="\r\n\r\n")break;}
                if(header.Length>=8192)return;
                var lines=header.ToString().Split(new[]{"\r\n"},StringSplitOptions.None);
                var request=lines[0].Split(' ');if(request.Length!=3)return;
                var headers=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
                for(int i=1;i<lines.Length;i++){int x=lines[i].IndexOf(':');if(x>0){string key=lines[i].Substring(0,x);if(headers.ContainsKey(key))return;headers[key]=lines[i].Substring(x+1).Trim();}}
                string origin,host,secret;headers.TryGetValue("Origin",out origin);headers.TryGetValue("Host",out host);headers.TryGetValue("X-Afterdark-Token",out secret);
                if(host!=("127.0.0.1:"+port)||origin==null||!Origins.Contains(origin)){Reply(s,403,null,"{}");return;}
                string method=request[0],path=request[1];
                bool status=path=="/status",apply=path.StartsWith("/apply/",StringComparison.Ordinal) && ValidId(path.Substring(7));
                bool update=path=="/update/status"||path=="/update/check"||path=="/update/on"||path=="/update/off";
                if(!status&&!apply&&!update&&path!="/import"){Reply(s,404,origin,"{}");return;}
                if(method=="OPTIONS"){Reply(s,204,origin,"");return;}
                if(!EqualToken(secret)){Reply(s,403,origin,"{}");return;}
                if(path=="/update/status"&&method=="GET"){Reply(s,200,origin,UpdateStatus());return;}
                if(update&&path!="/update/status"&&method=="POST"){
                    if(!Update(path.Substring(8))){Reply(s,500,origin,"{\"ok\":false}");return;}
                    Reply(s,200,origin,UpdateStatus());return;
                }
                if(path=="/import"&&method=="POST"){
                    string id="";
                    using(var dlg=new System.Windows.Forms.OpenFileDialog()){
                        dlg.Filter="Windows icon (*.ico)|*.ico";dlg.RestoreDirectory=true;
                        if(dlg.ShowDialog()==System.Windows.Forms.DialogResult.OK){
                            var info=new FileInfo(dlg.FileName);
                            if(!info.Extension.Equals(".ico",StringComparison.OrdinalIgnoreCase)||info.Length>2097152||info.Length<22){Reply(s,400,origin,"{}");return;}
                            byte[] bytes=File.ReadAllBytes(info.FullName);
                            if(bytes.Length>2097152||BitConverter.ToUInt32(bytes,0)!=65536){Reply(s,400,origin,"{}");return;}
                            using(var input=new MemoryStream(bytes))
                            using(var ico=new System.Drawing.Icon(input))
                            using(var bitmap=ico.ToBitmap()){
                                if(bitmap.Width<1)return;
                            }
                            using(var sha=System.Security.Cryptography.SHA256.Create())
                                id="ico"+BitConverter.ToString(sha.ComputeHash(bytes)).Replace("-","").ToLowerInvariant();
                            var dir=Directory.CreateDirectory(Path.Combine(root,"ImportedIcons"));
                            string outPath=Path.Combine(dir.FullName,id+".ico");
                            if(!File.Exists(outPath))File.WriteAllBytes(outPath,bytes);
                        }
                    }
                    Reply(s,200,origin,"{\"ok\":true,\"version\":\""+version+"\",\"id\":\""+id+"\"}");return;
                }
                if(status&&method=="GET"){
                    Reply(s,200,origin,"{\"ok\":true,\"version\":\""+version+"\",\"edition\":\""+edition+"\",\"id\":\""+Selected()+"\"}");return;
                }
                if(apply&&method=="POST"){
                    string id=path.Substring(7);
                    if(!Apply(id)){Reply(s,500,origin,"{\"ok\":false}");return;}
                    try{File.WriteAllText(Owner,edition);}catch{}
                    previousWindow=IntPtr.Zero;
                    bool win=ApplyWindowIcon(id);
                    int shortcutCount=0;try{Int32.TryParse(Read("spotify-shortcut-count.txt"),out shortcutCount);}catch{}
                    Reply(s,200,origin,"{\"ok\":true,\"id\":\""+id+"\",\"version\":\""+version+"\",\"windowIcon\":"+(win?"true":"false")+",\"spotifyShortcuts\":"+shortcutCount+"}");return;
                }
                Reply(s,405,origin,"{}");
            }catch{}
        }
    }
    [STAThread] static void Main(string[] args) {
        root=AppDomain.CurrentDomain.BaseDirectory;
        try {
            edition=Read("edition.txt");version=Read("release-version.txt");token=Read("icon-bridge-token.txt");
            if((edition!="Full"&&edition!="Gaming")||!Regex.IsMatch(version,@"\A[0-9]+\.[0-9]+\.[0-9]+\z")||!Regex.IsMatch(token,@"\A[a-f0-9]{64}\z"))return;
            port=edition=="Full"?47651:47652;
            var listener=new TcpListener(IPAddress.Loopback,port);listener.Start(5);
            try {
                // Test mode is invoked only by the Windows CI process, no remote endpoint
                // can set it. Normal sessions exit after Spotify has been absent for 30 seconds.
                bool test=args.Length==1 && args[0]=="--self-test";
                var last=DateTime.UtcNow;var checkedAt=DateTime.MinValue;
                while(test ? (DateTime.UtcNow-last).TotalSeconds<60 : (DateTime.UtcNow-last).TotalSeconds<30) {
                    if(!test && (DateTime.UtcNow-checkedAt).TotalSeconds>=3){checkedAt=DateTime.UtcNow;if(SpotifyRunning()){last=checkedAt;Refresh();}}
                    if(listener.Pending())Handle(listener.AcceptTcpClient());else Thread.Sleep(100);
                }
            } finally {listener.Stop();}
        }catch{}
    }
}
