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
    [DllImport("user32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
    static extern IntPtr LoadImage(IntPtr instance,string file,uint type,int cx,int cy,uint flags);
    [DllImport("user32.dll",SetLastError=true)]
    static extern IntPtr SendMessageTimeout(IntPtr hwnd,uint msg,UIntPtr wParam,IntPtr lParam,uint flags,uint milliseconds,out UIntPtr result);
    static readonly List<IntPtr> WindowIcons=new List<IntPtr>();
    static bool ApplyWindowIcon(string id) {
        string path=Path.Combine(root,"extension","icons","scene-logo-v3",id+".ico");
        var big=LoadImage(IntPtr.Zero,path,1,32,32,0x10);var small=LoadImage(IntPtr.Zero,path,1,16,16,0x10);
        if(big==IntPtr.Zero || small==IntPtr.Zero) return false;
        // Keep handles for the lifetime of the Spotify session; the process may
        // recreate windows and the shell may not honor a foreign window icon.
        WindowIcons.Add(big);WindowIcons.Add(small);
        bool changed=false;
        string a=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),"Spotify","Spotify.exe");
        string b=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Spotify","Spotify.exe");
        foreach(var p in Process.GetProcessesByName("Spotify")) using(p) {
            try{
                var exe=p.MainModule.FileName;
                if(p.SessionId!=Process.GetCurrentProcess().SessionId || (!String.Equals(exe,a,StringComparison.OrdinalIgnoreCase)&&!String.Equals(exe,b,StringComparison.OrdinalIgnoreCase))) continue;
                var hwnd=p.MainWindowHandle;if(hwnd==IntPtr.Zero)continue;
                UIntPtr result;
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
                if(!status&&!apply){Reply(s,404,origin,"{}");return;}
                if(method=="OPTIONS"){Reply(s,204,origin,"");return;}
                if(!EqualToken(secret)){Reply(s,403,origin,"{}");return;}
                if(status&&method=="GET"){
                    Reply(s,200,origin,"{\"ok\":true,\"version\":\""+version+"\",\"edition\":\""+edition+"\",\"id\":\""+Selected()+"\"}");return;
                }
                if(apply&&method=="POST"){
                    string id=path.Substring(7);
                    if(!Apply(id)){Reply(s,500,origin,"{\"ok\":false}");return;}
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
                    if(!test && (DateTime.UtcNow-checkedAt).TotalSeconds>=3){checkedAt=DateTime.UtcNow;if(SpotifyRunning())last=checkedAt;}
                    if(listener.Pending())Handle(listener.AcceptTcpClient());else Thread.Sleep(100);
                }
            } finally {listener.Stop();}
        }catch{}
    }
}
