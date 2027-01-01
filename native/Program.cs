using System.Diagnostics;
using System.ComponentModel;
using System.Drawing;
using System.Drawing.Drawing2D;
using Windows.Storage.Streams;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Windows.Forms;
using Windows.Media.Control;

namespace Afterdark.Native;

internal static class Program
{
    internal static readonly string Base = AppContext.BaseDirectory;
    internal static readonly string Edition = File.ReadAllText(Path.Combine(Base, "edition.txt")).Trim();
    internal static bool Gaming => Edition.Equals("Gaming", StringComparison.OrdinalIgnoreCase);
    internal static string Name => Gaming ? "Afterdark Spotify Gaming Edition" : "Afterdark Spotify";
    internal static string Folder => Gaming ? "SpotifyGamingNative" : "SpotifyNative";
    internal static string DataDir => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Afterdark", Folder+"-Settings");
    [STAThread]
    static int Main(string[] args)
    {
        try
        {
            var catalog = Catalog.Load();
            if (args.Contains("--self-test")) { SelfTest(catalog); return 0; }
            if(args.Contains("--ui-preview")){
                ApplicationConfiguration.Initialize();
                using var preview=new PlayerForm(catalog,true);
                preview.RenderPreviews(Path.Combine(Program.Base,"previews"));
                return 0;
            }
            using var mutex = new Mutex(true, "Local\\Afterdark-"+Folder, out bool first);
            if (!first) return 0;
            ApplicationConfiguration.Initialize();
            Application.Run(new PlayerForm(catalog));
            return 0;
        }
        catch (Exception e) {
            if (args.Contains("--self-test")||args.Contains("--ui-preview")) { Console.Error.WriteLine(e); return 1; }
            MessageBox.Show(e.Message, "Afterdark", MessageBoxButtons.OK, MessageBoxIcon.Error); return 1;
        }
    }
    static void SelfTest(Catalog c)
    {
        if(c.Items.Count!=250 || c.Items.Select(t=>t.Id).Distinct().Count()!=250
            || c.Items.Select(t=>string.Join(",",t.Colors)).Distinct().Count()!=250
            || c.Items.Count(t=>t.Category=="Formula 1")!=(Gaming?0:50)
            || c.Items.Count(t=>t.Category=="Gaming")!=(Gaming?120:70)) throw new Exception("Catalogue counts failed");
        if(c.Items.Any(t=>!File.Exists(c.IconPath(t.Id))||t.Colors.Length!=4||t.Colors.Any(s=>!Catalog.ValidHex(s))))throw new Exception("Invalid asset");
        var s=c.Clean(new Preferences{Theme="bad",Icon="999",Custom=new(){["bg"]="#abcdef",["accent"]="invalid"},Favorites=new(){Theme=["001","001","bad"]}});
        if(s.Theme!=c.DefaultId||s.Icon!="default"||s.Custom.Count!=1||s.Favorites.Theme.Count!=1)throw new Exception("Settings validation failed");
        var again=c.Clean(JsonSerializer.Deserialize<Preferences>(JsonSerializer.Serialize(s,Catalog.Json),Catalog.Json));
        if(again.Custom["bg"]!="#abcdef")throw new Exception("Settings roundtrip failed");
        if(!SpotifySession.IsSpotify("Spotify.exe")||!SpotifySession.IsSpotify("SpotifyAB.SpotifyMusic_zpdnekdrzrea0!Spotify")||SpotifySession.IsSpotify("chrome.exe"))throw new Exception("Session isolation failed");
        if(!SpotifySession.TryUri("https://open.spotify.com/playlist/1234567890AbcdefghijkL?si=x",out var uri)||uri!="spotify:playlist:1234567890AbcdefghijkL"||SpotifySession.TryUri("https://example.com/track/1234567890AbcdefghijkL",out _))throw new Exception("URI validation failed");
    }
}
internal sealed record Theme(string Id, string Name, string Category, string[] Colors)
{
    public override string ToString()=>Name+"  ·  "+Category+"  #"+Id;
}
internal sealed class Favorites
{
    public List<string> Theme {get;set;}=[];
    public List<string> Icon {get;set;}=[];
}
internal sealed class Preferences
{
    public int Version {get;set;}=1;
    public string Theme {get;set;}="";
    public string Icon {get;set;}="default";
    public bool Enabled {get;set;}=true;
    public bool Motion {get;set;}=true;
    public Dictionary<string,string> Custom {get;set;}=[];
    public Favorites Favorites {get;set;}=new();
}
internal sealed class Catalog
{
    internal static readonly JsonSerializerOptions Json=new(JsonSerializerDefaults.Web){WriteIndented=true};
    internal List<Theme> Items {get;}
    internal Dictionary<string,Theme> Map {get;}
    internal string DefaultId {get;}
    private Catalog(List<Theme> items){Items=items; Map=items.ToDictionary(t=>t.Id); DefaultId=items.Single(t=>t.Name=="Afterdark Graphite").Id;}
    internal static Catalog Load()=>new(JsonSerializer.Deserialize<List<Theme>>(File.ReadAllText(Path.Combine(Program.Base,"catalog.json")),Json)??throw new Exception("Catalogue is missing."));
    internal static bool ValidHex(string? value)=>value!=null&&value.Length==7&&Regex.IsMatch(value,"^#[0-9a-fA-F]{6}$");
    internal string IconPath(string id)=>Path.Combine(Program.Base,"icons",(id=="default"?"221":id)+".ico");
    internal Preferences Defaults()=>new(){Theme=DefaultId};
    internal Preferences Clean(Preferences? p)
    {
        p??=Defaults(); p.Version=1;
        if(p.Theme==null||!Map.ContainsKey(p.Theme))p.Theme=DefaultId;
        if(p.Icon==null||(!Map.ContainsKey(p.Icon)&&p.Icon!="default"))p.Icon="default";
        p.Custom=(p.Custom??[]).Where(x=>new[]{"bg","panel","accent","edge"}.Contains(x.Key)&&ValidHex(x.Value)).ToDictionary(x=>x.Key,x=>x.Value);
        p.Favorites??=new();
        p.Favorites.Theme=(p.Favorites.Theme??[]).Where(x=>x!=null&&Map.ContainsKey(x)).Distinct().ToList();
        p.Favorites.Icon=(p.Favorites.Icon??[]).Where(x=>x!=null&&Map.ContainsKey(x)).Distinct().ToList();
        return p;
    }
    internal Color[] Palette(Preferences p)
    {
        var theme=p.Enabled?Map[p.Theme]:Map[DefaultId];
        return theme.Colors.Select((v,i)=>ColorTranslator.FromHtml(p.Enabled&&p.Custom.TryGetValue(new[]{"bg","panel","accent","edge"}[i],out var c)?c:v)).ToArray();
    }
    internal static Color Text(Color c)
    {
        double Lin(byte v){double x=v/255.0;return x<=.04045?x/12.92:Math.Pow((x+.055)/1.055,2.4);}
        return .2126*Lin(c.R)+.7152*Lin(c.G)+.0722*Lin(c.B)>.179?Color.FromArgb(16,16,16):Color.White;
    }
    internal Preferences LoadPrefs()
    {
        try{var f=Path.Combine(Program.DataDir,"settings.json");if(File.Exists(f)&&new FileInfo(f).Length<=262144)return Clean(JsonSerializer.Deserialize<Preferences>(File.ReadAllText(f),Json));}catch{}
        return Defaults();
    }
    internal void Save(Preferences s)
    {
        Directory.CreateDirectory(Program.DataDir);
        var f=Path.Combine(Program.DataDir,"settings.json");
        File.WriteAllText(f+".tmp",JsonSerializer.Serialize(Clean(s),Json));File.Move(f+".tmp",f,true);
    }
}
internal static class SpotifySession
{
    internal static bool IsSpotify(string? id)
    {
        if(string.IsNullOrWhiteSpace(id))return false;
        return id.Equals("Spotify",StringComparison.OrdinalIgnoreCase)||id.Equals("Spotify.exe",StringComparison.OrdinalIgnoreCase)
            ||id.EndsWith("\\Spotify.exe",StringComparison.OrdinalIgnoreCase)
            ||id.StartsWith("SpotifyAB.SpotifyMusic_",StringComparison.OrdinalIgnoreCase);
    }
    internal static bool TryUri(string value,out string uri)
    {
        uri="";
        var m=Regex.Match(value.Trim(),@"^spotify:(track|album|playlist|artist|episode|show):([A-Za-z0-9]{22})$",RegexOptions.CultureInvariant);
        if(m.Success){uri=m.Value;return true;}
        if(!Uri.TryCreate(value.Trim(),UriKind.Absolute,out var u)||u.Scheme!="https"||u.Host!="open.spotify.com"||!u.IsDefaultPort||u.UserInfo.Length>0)return false;
        m=Regex.Match(u.AbsolutePath,@"^/(?:intl-[a-zA-Z-]+/)?(track|album|playlist|artist|episode|show)/([A-Za-z0-9]{22})/?$",RegexOptions.CultureInvariant);
        if(!m.Success)return false;
        uri="spotify:"+m.Groups[1].Value+":"+m.Groups[2].Value;return true;
    }
}
internal static class UiPaint
{
    internal static Color Mix(Color a,Color b,double t)=>Color.FromArgb((int)(a.R+(b.R-a.R)*t),(int)(a.G+(b.G-a.G)*t),(int)(a.B+(b.B-a.B)*t));
    internal static GraphicsPath Rounded(Rectangle r,int radius)
    {
        var p=new GraphicsPath();int d=Math.Min(Math.Min(r.Width,r.Height),radius*2);
        if(d<=1){p.AddRectangle(r);return p;}
        p.AddArc(r.X,r.Y,d,d,180,90);p.AddArc(r.Right-d,r.Y,d,d,270,90);
        p.AddArc(r.Right-d,r.Bottom-d,d,d,0,90);p.AddArc(r.X,r.Bottom-d,d,d,90,90);p.CloseFigure();return p;
    }
}
internal sealed class SoftButton : Button
{
    bool hover;
    public SoftButton(){SetStyle(ControlStyles.OptimizedDoubleBuffer|ControlStyles.UserPaint|ControlStyles.AllPaintingInWmPaint,true);FlatStyle=FlatStyle.Flat;FlatAppearance.BorderSize=0;UseVisualStyleBackColor=false;Cursor=Cursors.Hand;}
    protected override void OnMouseEnter(EventArgs e){hover=true;Invalidate();base.OnMouseEnter(e);}
    protected override void OnMouseLeave(EventArgs e){hover=false;Invalidate();base.OnMouseLeave(e);}
    protected override void OnEnabledChanged(EventArgs e){Invalidate();base.OnEnabledChanged(e);}
    protected override void OnPaint(PaintEventArgs e)
    {
        var g=e.Graphics;g.SmoothingMode=SmoothingMode.AntiAlias;g.Clear(Parent?.BackColor??BackColor);
        var fill=Enabled?(hover?UiPaint.Mix(BackColor,ForeColor,.11):BackColor):UiPaint.Mix(BackColor,Parent?.BackColor??BackColor,.6);
        var fore=Enabled?ForeColor:UiPaint.Mix(ForeColor,fill,.48);
        using var p=UiPaint.Rounded(new Rectangle(1,1,Math.Max(1,Width-3),Math.Max(1,Height-3)),10);using var b=new SolidBrush(fill);g.FillPath(b,p);
        TextRenderer.DrawText(g,Text,Font,ClientRectangle,fore,TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis|TextFormatFlags.NoPrefix);
        if(Focused&&ShowFocusCues){using var pen=new Pen(fore,1){DashStyle=DashStyle.Dot};g.DrawPath(pen,p);}
    }
}
internal sealed class SeekBar:Control
{
    int value;bool moving;
    [DesignerSerializationVisibility(DesignerSerializationVisibility.Hidden)]
    internal int Maximum{get;set;}=1000;
    [DesignerSerializationVisibility(DesignerSerializationVisibility.Hidden)]
    internal int Value{get=>value;set{int v=Math.Clamp(value,0,Maximum);if(v!=this.value){this.value=v;Invalidate();}}}
    [DesignerSerializationVisibility(DesignerSerializationVisibility.Hidden)]
    internal Color Accent{get;set;}=Color.MediumPurple;
    [DesignerSerializationVisibility(DesignerSerializationVisibility.Hidden)]
    internal Color Rail{get;set;}=Color.DarkGray;
    public SeekBar(){SetStyle(ControlStyles.OptimizedDoubleBuffer|ControlStyles.UserPaint|ControlStyles.AllPaintingInWmPaint,true);TabStop=true;AccessibleRole=AccessibleRole.Slider;AccessibleName="Playback position";Cursor=Cursors.Hand;}
    protected override void OnPaint(PaintEventArgs e)
    {var g=e.Graphics;g.SmoothingMode=SmoothingMode.AntiAlias;g.Clear(BackColor);int x=9,y=Height/2,w=Math.Max(1,Width-18);int pos=x+(int)(w*(double)Value/Maximum);
     using var rail=new Pen(Rail,5){StartCap=LineCap.Round,EndCap=LineCap.Round};g.DrawLine(rail,x,y,x+w,y);
     using var fill=new Pen(Accent,5){StartCap=LineCap.Round,EndCap=LineCap.Round};if(pos>x)g.DrawLine(fill,x,y,pos,y);
     using var dot=new SolidBrush(Accent);g.FillEllipse(dot,pos-7,y-7,14,14);if(Focused&&Enabled)ControlPaint.DrawFocusRectangle(g,new Rectangle(0,0,Width-1,Height-1));}
    void At(int x)=>Value=(int)Math.Clamp((x-9)*1000.0/Math.Max(1,Width-18),0,1000);
    protected override void OnMouseDown(MouseEventArgs e){if(e.Button==MouseButtons.Left){Focus();moving=true;Capture=true;At(e.X);}base.OnMouseDown(e);}
    protected override void OnMouseMove(MouseEventArgs e){if(moving)At(e.X);base.OnMouseMove(e);}
    protected override void OnMouseUp(MouseEventArgs e){if(moving){At(e.X);moving=false;Capture=false;}base.OnMouseUp(e);}
    protected override bool IsInputKey(Keys keyData)=>keyData is Keys.Left or Keys.Right or Keys.Home or Keys.End or Keys.PageUp or Keys.PageDown||base.IsInputKey(keyData);
    protected override void OnKeyDown(KeyEventArgs e){if(e.KeyCode==Keys.Left)Value-=10;else if(e.KeyCode==Keys.Right)Value+=10;else if(e.KeyCode==Keys.Home)Value=0;else if(e.KeyCode==Keys.End)Value=Maximum;else if(e.KeyCode==Keys.PageUp)Value+=100;else if(e.KeyCode==Keys.PageDown)Value-=100;base.OnKeyDown(e);}
}
internal sealed class CoverView:Control
{
    Image? art;
    [DesignerSerializationVisibility(DesignerSerializationVisibility.Hidden)]
    internal Color Accent{get;set;}=Color.MediumPurple;
    internal void SetImage(Image? image){var old=art;art=image;old?.Dispose();Invalidate();}
    public CoverView(){SetStyle(ControlStyles.OptimizedDoubleBuffer|ControlStyles.UserPaint|ControlStyles.AllPaintingInWmPaint,true);AccessibleName="Album artwork";}
    protected override void Dispose(bool disposing){if(disposing){art?.Dispose();art=null;}base.Dispose(disposing);}
    protected override void OnPaint(PaintEventArgs e)
    {
        var g=e.Graphics;g.SmoothingMode=SmoothingMode.AntiAlias;g.InterpolationMode=InterpolationMode.HighQualityBicubic;g.Clear(Parent?.BackColor??BackColor);
        var bounds=new Rectangle(0,0,Math.Max(1,Width-1),Math.Max(1,Height-1));using var path=UiPaint.Rounded(bounds,18);g.SetClip(path);
        if(art!=null){double scale=Math.Max((double)Width/art.Width,(double)Height/art.Height);int w=(int)(art.Width*scale),h=(int)(art.Height*scale);g.DrawImage(art,new Rectangle((Width-w)/2,(Height-h)/2,w,h));}
        else{using var gradient=new LinearGradientBrush(bounds,UiPaint.Mix(BackColor,Accent,.18),UiPaint.Mix(BackColor,Accent,.45),130);g.FillRectangle(gradient,bounds);
            using var pen=new Pen(Color.FromArgb(70,Accent),2);int d=Math.Min(Width,Height);for(int i=1;i<=5;i++){int r=d*i/6;g.DrawEllipse(pen,(Width-r)/2,(Height-r)/2,r,r);}
            using var font=new Font("Segoe UI Symbol",Math.Max(30,Math.Min(72,d/5f)),FontStyle.Regular);TextRenderer.DrawText(g,"♪",font,bounds,Catalog.Text(UiPaint.Mix(BackColor,Accent,.3)),TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter);}
        g.ResetClip();
    }
}
internal sealed class PlayerForm : Form
{
    readonly Catalog catalog;
    Preferences prefs;
    readonly Panel sidebar=new(){Tag="surface"},content=new(),pageHost=new(),player=new(),studio=new(),playerCard=new(){Tag="surface"};
    readonly Label brand=new(){Text="AFTERDARK",Font=new Font("Segoe UI",15,FontStyle.Bold),AutoEllipsis=true},brandSub=new(){Text=Program.Gaming?"GAMING EDITION":"MUSIC PLAYER",Font=new Font("Segoe UI",9,FontStyle.Bold),Tag="muted"};
    readonly Label pageTitle=new(){Text="Now playing",Font=new Font("Segoe UI",27,FontStyle.Bold),AutoEllipsis=true,UseMnemonic=false};
    readonly SoftButton navPlayer=new(){Text="Now playing"},navStudio=new(){Text="Themes & icons"},navSpotify=new(){Text="Open Spotify"},navLink=new(){Text="Open music link"},navRam=new(){Text="Measure RAM"};
    readonly Label status=new(){AutoEllipsis=true,Font=new Font("Segoe UI",11),Tag="muted"};
    readonly Label track=new(){Font=new Font("Segoe UI",29,FontStyle.Bold),AutoEllipsis=true,Text="No active Spotify session"};
    readonly Label artist=new(){Font=new Font("Segoe UI",18),AutoEllipsis=true,Tag="muted"};
    readonly Label album=new(){Font=new Font("Segoe UI",12),AutoEllipsis=true,Tag="muted"};
    readonly Label timelineLabel=new(){Text="0:00 / 0:00",TextAlign=ContentAlignment.MiddleRight,Font=new Font("Segoe UI",11),Tag="muted"};
    readonly SeekBar seek=new(){Enabled=false};
    readonly SoftButton previous=new(){Text="◀◀",Enabled=false,AccessibleName="Previous track"},play=new(){Text="Play",Enabled=false,AccessibleName="Play or pause",Tag="primary"},next=new(){Text="▶▶",Enabled=false,AccessibleName="Next track"};
    readonly CoverView cover=new();
    readonly Label memory=new(){AutoEllipsis=true,Font=new Font("Segoe UI",10),Tag="muted"};
    string? coverKey;
    bool studioOpen;
    readonly bool previewMode;
    readonly TextBox search=new(){PlaceholderText="Search themes or icons",Dock=DockStyle.Fill};
    readonly ComboBox collection=new(){DropDownStyle=ComboBoxStyle.DropDownList,Dock=DockStyle.Fill};
    readonly ComboBox mode=new(){DropDownStyle=ComboBoxStyle.DropDownList,Dock=DockStyle.Fill};
    readonly CheckBox onlyFav=new(){Text="Favourites only",AutoSize=true},enabled=new(){Text="Apply selected theme",AutoSize=true};
    readonly ListBox list=new(){Dock=DockStyle.Fill,IntegralHeight=false,DrawMode=DrawMode.OwnerDrawFixed,ItemHeight=50,BorderStyle=BorderStyle.None};
    readonly Label previewName=new(){AutoSize=true,Font=new Font("Segoe UI",17,FontStyle.Bold),MaximumSize=new Size(440,0)};
    readonly PictureBox iconPreview=new(){Size=new Size(76,76),SizeMode=PictureBoxSizeMode.Zoom};
    readonly Panel[] swatches=[new(),new(),new(),new()];
    readonly Label studioStatus=new(){AutoSize=true,MaximumSize=new Size(420,0)};
    readonly System.Windows.Forms.Timer clock=new(){Interval=1000};
    GlobalSystemMediaTransportControlsSessionManager? manager;
    GlobalSystemMediaTransportControlsSession? media;
    Icon? activeIcon;
    string? activeIconId;
    bool refreshing,refreshAgain,commandBusy,playing,dragging,updating;
    TimeSpan start,end,position;DateTimeOffset lastUpdate;double playbackRate=1;
    protected override void Dispose(bool disposing)
    {
        if(disposing){clock.Stop();clock.Dispose();Detach();if(manager!=null)manager.SessionsChanged-=ManagerChanged;iconPreview.Image?.Dispose();activeIcon?.Dispose();}
        base.Dispose(disposing);
    }
    internal PlayerForm(Catalog c,bool previewMode=false)
    {
        catalog=c;this.previewMode=previewMode;prefs=previewMode?c.Defaults():c.LoadPrefs();
        Text=Program.Name+"  ·  Native";MinimumSize=new Size(980,690);Size=new Size(1240,820);StartPosition=FormStartPosition.CenterScreen;
        Font=new Font("Segoe UI",12);AutoScaleMode=AutoScaleMode.Dpi;DoubleBuffered=true;
        Controls.AddRange([sidebar,content]);
        sidebar.Controls.AddRange([brand,brandSub,navPlayer,navStudio,navSpotify,navLink,navRam,memory]);
        content.Controls.AddRange([pageTitle,status,pageHost]);pageHost.Controls.AddRange([player,studio]);
        foreach(var b in new[]{navPlayer,navStudio,navSpotify,navLink,navRam})b.Font=new Font("Segoe UI",12,FontStyle.Bold);
        navPlayer.Click+=(_,_)=>SwitchPage(false);navStudio.Click+=(_,_)=>SwitchPage(true);
        navSpotify.Click+=(_,_)=>Launch("spotify:");navLink.Click+=(_,_)=>OpenContent();navRam.Click+=(_,_)=>Measure();
        BuildPlayer();BuildStudio();ApplyTheme();Populate();SwitchPage(false);
        Layout+=(_,_)=>ArrangeShell();player.Layout+=(_,_)=>ArrangePlayer();
        ArrangeShell();
        clock.Tick+=(_,_)=>UpdateTimeline();
        if(!previewMode)Shown+=async(_,_)=>await Connect();
        Resize+=(_,_)=>SetClock();
    }
    void SwitchPage(bool theme){studioOpen=theme;player.Visible=!theme;studio.Visible=theme;pageTitle.Text=theme?"Themes & icons":"Now playing";ApplyTheme();ArrangeShell();SetClock();}
    void ArrangeShell()
    {
        if(ClientSize.Width<100||ClientSize.Height<100)return;
        int side=Math.Clamp(ClientSize.Width/6,190,252);int margin=22;
        sidebar.SetBounds(0,0,side,ClientSize.Height);content.SetBounds(side,0,ClientSize.Width-side,ClientSize.Height);
        int sw=side-2*margin;brand.SetBounds(margin,25,sw,45);brandSub.SetBounds(margin,70,sw,28);
        navPlayer.SetBounds(margin,128,sw,50);navStudio.SetBounds(margin,187,sw,50);
        navSpotify.SetBounds(margin,ClientSize.Height-210,sw,46);navLink.SetBounds(margin,ClientSize.Height-156,sw,46);navRam.SetBounds(margin,ClientSize.Height-102,sw,42);memory.SetBounds(margin,ClientSize.Height-54,sw,48);
        pageTitle.SetBounds(30,22,Math.Max(100,content.Width-60),48);status.SetBounds(32,72,Math.Max(100,content.Width-64),30);
        pageHost.SetBounds(24,112,Math.Max(100,content.Width-48),Math.Max(100,content.Height-136));
        player.SetBounds(0,0,pageHost.Width,pageHost.Height);studio.SetBounds(0,0,pageHost.Width,pageHost.Height);ArrangePlayer();
    }
    static Button Btn(string text,Action action){var b=new SoftButton{Text=text,AutoSize=true,MinimumSize=new Size(105,40),Margin=new Padding(4)};b.Click+=(_,_)=>action();return b;}
    static FlowLayoutPanel Row(params Control[] controls){var p=new FlowLayoutPanel{AutoSize=true,AutoSizeMode=AutoSizeMode.GrowAndShrink,Dock=DockStyle.Top,WrapContents=true,Margin=new Padding(0,5,0,5)};p.Controls.AddRange(controls);return p;}
    static TableLayoutPanel Vertical(){var p=new TableLayoutPanel{Dock=DockStyle.Fill,ColumnCount=1,AutoScroll=true,Padding=new Padding(16),Tag="surface"};p.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));return p;}
    static void Add(TableLayoutPanel p,Control control){int row=p.RowCount++;p.RowStyles.Add(new RowStyle(SizeType.AutoSize));control.Margin=new Padding(3,7,3,7);p.Controls.Add(control,0,row);}
    void BuildPlayer()
    {
        player.Controls.Add(playerCard);playerCard.Controls.AddRange([cover,track,artist,album,seek,timelineLabel,previous,play,next]);
        previous.Font=next.Font=new Font("Segoe UI Symbol",17,FontStyle.Bold);play.Font=new Font("Segoe UI",17,FontStyle.Bold);
        previous.Click+=async(_,_)=>await Command(async s=>await s.TrySkipPreviousAsync());
        next.Click+=async(_,_)=>await Command(async s=>await s.TrySkipNextAsync());
        play.Click+=async(_,_)=>await Command(async s=>playing?await s.TryPauseAsync():await s.TryPlayAsync());
        seek.MouseDown+=(_,_)=>dragging=true;
        seek.MouseUp+=async(_,_)=>{dragging=false;await SeekTo();};
        seek.KeyUp+=async(_,e)=>{if(e.KeyCode is Keys.Left or Keys.Right or Keys.Home or Keys.End or Keys.PageUp or Keys.PageDown)await SeekTo();};
    }
    void ArrangePlayer()
    {
        if(player.Width<300||player.Height<200)return;
        int w=Math.Min(1200,player.Width-12),h=Math.Min(670,player.Height-12);
        int x=(player.Width-w)/2,y=(player.Height-h)/2;
        playerCard.SetBounds(x,y,w,h);
        int pad=Math.Max(20,Math.Min(40,w/24));int art=Math.Max(150,Math.Min(Math.Min(w/2-2*pad,h-160),420));
        int artY=Math.Max(pad,(h-148-art)/2);
        cover.SetBounds(pad,artY,art,art);
        int tx=pad+art+pad,tw=Math.Max(100,w-tx-pad);
        int ty=artY+Math.Max(0,(art-200)/2);
        track.SetBounds(tx,ty,tw,104);artist.SetBounds(tx,ty+109,tw,58);album.SetBounds(tx,ty+173,tw,47);
        int railY=h-136;seek.SetBounds(pad,railY,w-2*pad,30);timelineLabel.SetBounds(pad,railY+30,w-2*pad,26);
        int center=w/2;previous.SetBounds(center-174,h-72,82,50);play.SetBounds(center-79,h-77,158,60);next.SetBounds(center+92,h-72,82,50);
    }
    void OpenContent()
    {
        using var d=new Form{Text="Open Spotify content",StartPosition=FormStartPosition.CenterParent,ClientSize=new Size(560,170),FormBorderStyle=FormBorderStyle.FixedDialog,MaximizeBox=false,MinimizeBox=false,BackColor=BackColor,ForeColor=ForeColor,Font=Font};
        var input=new TextBox{PlaceholderText="Paste a Spotify content link",Bounds=new Rectangle(24,28,512,40),Font=Font};var open=new SoftButton{Text="Open in Spotify",Bounds=new Rectangle(338,88,198,48),BackColor=play.BackColor,ForeColor=play.ForeColor,DialogResult=DialogResult.OK};d.Controls.AddRange([input,open]);d.AcceptButton=open;
        if(d.ShowDialog(this)==DialogResult.OK){if(SpotifySession.TryUri(input.Text,out var u))Launch(u);else status.Text="Paste a valid Spotify content link.";}
    }
    internal void RenderPreviews(string dir)
    {
        Directory.CreateDirectory(dir);track.Text="Midnight listening session";artist.Text="Demo artist";album.Text="Demo album";status.Text="Design preview · no live Spotify session";play.Text="Play";play.Enabled=true;previous.Enabled=next.Enabled=true;seek.Value=420;timelineLabel.Text="1:42 / 4:03";
        Show();foreach(var (size,label) in new[]{(new Size(1000,650),"compact"),(new Size(1200,760),"desktop"),(new Size(1700,980),"wide")}){
            ClientSize=size;SwitchPage(false);ArrangeShell();Application.DoEvents();ValidateLayout();
            CaptureClient(Path.Combine(dir,"player-"+label+".png"));
        }
        ClientSize=new Size(1200,760);SwitchPage(true);ArrangeShell();Application.DoEvents();CaptureClient(Path.Combine(dir,"theme-studio.png"));Hide();
    }
    void CaptureClient(string file)
    {
        using var b=new Bitmap(ClientSize.Width,ClientSize.Height);
        using(var g=Graphics.FromImage(b))g.Clear(BackColor);
        foreach(var panel in new[]{sidebar,content})
        {
            using var part=new Bitmap(panel.Width,panel.Height);
            panel.DrawToBitmap(part,new Rectangle(Point.Empty,panel.Size));
            using var g=Graphics.FromImage(b);g.DrawImageUnscaled(part,panel.Location);
        }
        b.Save(file);
    }
    void ValidateLayout()
    {
        if(new Control[]{cover,play,track,artist,album,seek,timelineLabel,previous,next}.Any(c=>!playerCard.ClientRectangle.Contains(c.Bounds))||cover.Bounds.IntersectsWith(track.Bounds)||cover.Bounds.IntersectsWith(seek.Bounds)||track.Bounds.IntersectsWith(artist.Bounds)||album.Bounds.IntersectsWith(seek.Bounds))throw new Exception("Player layout exceeds its card or controls overlap");
    }
    void BuildStudio()
    {
        var panel=new TableLayoutPanel{Dock=DockStyle.Fill,Padding=new Padding(8),ColumnCount=2,RowCount=1};panel.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,56));panel.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,44));studio.Controls.Add(panel);
        var left=new TableLayoutPanel{Dock=DockStyle.Fill,ColumnCount=1,RowCount=5,Padding=new Padding(16),Tag="surface",Margin=new Padding(0,0,12,0)};left.RowStyles.Add(new RowStyle(SizeType.AutoSize));left.RowStyles.Add(new RowStyle(SizeType.AutoSize));left.RowStyles.Add(new RowStyle(SizeType.AutoSize));left.RowStyles.Add(new RowStyle(SizeType.AutoSize));left.RowStyles.Add(new RowStyle(SizeType.Percent,100));
        mode.Items.AddRange(new object[]{"Colour themes","App icons"});mode.SelectedIndex=0;collection.Items.Add("All collections");foreach(var group in catalog.Items.Select(t=>t.Category).Distinct())collection.Items.Add(group);collection.SelectedIndex=0;
        left.Controls.Add(mode,0,0);left.Controls.Add(search,0,1);left.Controls.Add(collection,0,2);left.Controls.Add(onlyFav,0,3);left.Controls.Add(list,0,4);panel.Controls.Add(left,0,0);
        var right=Vertical();panel.Controls.Add(right,1,0);Add(right,previewName);
        var colors=new TableLayoutPanel{ColumnCount=4,RowCount=1,Dock=DockStyle.Top,Height=46};for(int i=0;i<4;i++){colors.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,25));swatches[i].Dock=DockStyle.Fill;colors.Controls.Add(swatches[i],i,0);}Add(right,colors);Add(right,iconPreview);
        Add(right,Row(Btn("Apply selected",Pick),Btn("Toggle favourite",ToggleFavorite)));Add(right,enabled);
        Add(right,new Label{Text="Custom colours",AutoSize=true});
        var custom=new FlowLayoutPanel{Dock=DockStyle.Top,AutoSize=true};foreach(var pair in new[]{("Background","bg",0),("Panel","panel",1),("Accent","accent",2),("Border","edge",3)}){var item=pair;custom.Controls.Add(Btn(item.Item1,()=>Custom(item.Item2,item.Item3)));}Add(right,custom);
        Add(right,Row(Btn("Reset custom colours",()=>{prefs.Custom.Clear();Commit("Custom colours reset.");}),Btn("Default icon",()=>{prefs.Icon="default";Commit("Default icon restored.");})));
        Add(right,Row(Btn("Export settings",Export),Btn("Import settings",Import),Btn("Restore defaults",()=>{if(MessageBox.Show("Restore default theme, icon and favourites?",Program.Name,MessageBoxButtons.YesNo)==DialogResult.Yes){prefs=catalog.Defaults();Commit("Defaults restored.");}})));
        Add(right,Row(Btn("Update desktop icon",DesktopIcon)));Add(right,studioStatus);
        mode.SelectedIndexChanged+=(_,_)=>Populate();collection.SelectedIndexChanged+=(_,_)=>Populate();search.TextChanged+=(_,_)=>Populate();onlyFav.CheckedChanged+=(_,_)=>Populate();list.SelectedIndexChanged+=(_,_)=>Preview();list.DoubleClick+=(_,_)=>Pick();list.DrawItem+=DrawThemeItem;
        enabled.CheckedChanged+=(_,_)=>{if(!updating){prefs.Enabled=enabled.Checked;Commit("Theme setting saved.");}};
    }
    bool Icons=>mode.SelectedIndex==1;
    List<string> Favs=>Icons?prefs.Favorites.Icon:prefs.Favorites.Theme;
    void Populate()
    {
        string? selected=(list.SelectedItem as Theme)?.Id??(Icons?prefs.Icon:prefs.Theme);
        var query=search.Text.Trim();var group=collection.SelectedItem as string;
        var values=catalog.Items.Where(t=>(group=="All collections"||t.Category==group)&&(!onlyFav.Checked||Favs.Contains(t.Id))&&(t.Name.Contains(query,StringComparison.OrdinalIgnoreCase)||t.Category.Contains(query,StringComparison.OrdinalIgnoreCase)||t.Id.Contains(query)));
        list.BeginUpdate();list.Items.Clear();foreach(var t in values)list.Items.Add(t);list.EndUpdate();
        int index=-1;for(int i=0;i<list.Items.Count;i++)if(((Theme)list.Items[i]).Id==selected){index=i;break;}
        if(list.Items.Count>0)list.SelectedIndex=index>=0?index:0;else Preview();
    }
    void Preview()
    {
        var t=list.SelectedItem as Theme;
        previewName.Text=t==null?"No matching designs":t.Name+"  #"+t.Id+(Favs.Contains(t.Id)?"  ★":"");
        for(int i=0;i<4;i++)swatches[i].BackColor=t==null?Color.DimGray:ColorTranslator.FromHtml(t.Colors[i]);
        iconPreview.Visible=Icons;var old=iconPreview.Image;iconPreview.Image=null;old?.Dispose();
        if(t!=null&&Icons){try{using var icon=new Icon(catalog.IconPath(t.Id),64,64);iconPreview.Image=icon.ToBitmap();}catch{}}
    }
    void Pick(){if(list.SelectedItem is not Theme t)return;if(Icons)prefs.Icon=t.Id;else{prefs.Theme=t.Id;prefs.Enabled=true;prefs.Custom.Clear();}Commit(t.Name+" applied.");}
    void ToggleFavorite(){if(list.SelectedItem is not Theme t)return;if(!Favs.Remove(t.Id))Favs.Add(t.Id);Commit("Favourites saved.");Populate();}
    void Custom(string key,int i){using var dialog=new ColorDialog{Color=catalog.Palette(prefs)[i],FullOpen=true};if(dialog.ShowDialog(this)==DialogResult.OK){var c=dialog.Color;prefs.Custom[key]=$"#{c.R:X2}{c.G:X2}{c.B:X2}";prefs.Enabled=true;Commit("Custom colour applied.");}}
    void Commit(string message){prefs=catalog.Clean(prefs);try{catalog.Save(prefs);studioStatus.Text=message;}catch(Exception e){studioStatus.Text="Settings could not be saved: "+e.Message;}ApplyTheme();Preview();}
    void DrawThemeItem(object? sender,DrawItemEventArgs e)
    {
        if(e.Index<0||e.Index>=list.Items.Count)return;var t=(Theme)list.Items[e.Index];bool selected=(e.State&DrawItemState.Selected)!=0;
        var color=selected?UiPaint.Mix(list.BackColor,play.BackColor,.26):list.BackColor;
        using var bg=new SolidBrush(color);e.Graphics.FillRectangle(bg,e.Bounds);
        for(int i=0;i<4;i++){using var b=new SolidBrush(ColorTranslator.FromHtml(t.Colors[i]));e.Graphics.FillRectangle(b,e.Bounds.X+9+i*10,e.Bounds.Y+9,10,e.Bounds.Height-18);}
        var fg=Catalog.Text(color);var title=new Rectangle(e.Bounds.X+60,e.Bounds.Y+3,Math.Max(1,e.Bounds.Width-68),25);
        TextRenderer.DrawText(e.Graphics,t.Name+(Favs.Contains(t.Id)?"  ★":""),list.Font,title,fg,TextFormatFlags.SingleLine|TextFormatFlags.EndEllipsis|TextFormatFlags.NoPrefix);
        TextRenderer.DrawText(e.Graphics,t.Category,list.Font,new Rectangle(title.X,e.Bounds.Y+25,title.Width,20),UiPaint.Mix(fg,color,.24),TextFormatFlags.SingleLine|TextFormatFlags.EndEllipsis|TextFormatFlags.NoPrefix);
    }
    void ApplyTheme()
    {
        var colors=catalog.Palette(prefs);var bg=colors[0];var panel=colors[1];var accent=colors[2];var edge=colors[3];
        if(bg.ToArgb()==panel.ToArgb())panel=UiPaint.Mix(bg,Catalog.Text(bg),.08);
        void Walk(Control parent){foreach(Control c in parent.Controls){
            if(swatches.Contains(c))continue;
            var baseColor=parent.BackColor;
            if(c is Button b){bool primary=c==play||(studioOpen?c==navStudio:c==navPlayer);b.BackColor=primary?accent:UiPaint.Mix(baseColor,Catalog.Text(baseColor),.09);b.ForeColor=Catalog.Text(b.BackColor);b.Invalidate();}
            else if(c is TextBox or ComboBox or ListBox){c.BackColor=UiPaint.Mix(panel,Catalog.Text(panel),.05);c.ForeColor=Catalog.Text(c.BackColor);c.Invalidate();}
            else if(c is CoverView cv){cv.BackColor=panel;cv.Accent=accent;cv.Invalidate();}
            else if(c is SeekBar sb){sb.BackColor=baseColor;sb.Accent=accent;sb.Rail=UiPaint.Mix(baseColor,Catalog.Text(baseColor),.23);sb.Invalidate();}
            else if(c is Panel or Label or CheckBox or PictureBox){c.BackColor=c.Tag as string=="surface"?panel:baseColor;c.ForeColor=Catalog.Text(c.BackColor);if(c.Tag as string=="muted")c.ForeColor=UiPaint.Mix(c.ForeColor,c.BackColor,.25);}
            Walk(c);
        }}
        BackColor=bg;ForeColor=Catalog.Text(bg);Walk(this);
        updating=true;enabled.Checked=prefs.Enabled;updating=false;
        if(activeIconId!=prefs.Icon)try{var replacement=new Icon(catalog.IconPath(prefs.Icon));var old=activeIcon;activeIcon=replacement;Icon=activeIcon;activeIconId=prefs.Icon;old?.Dispose();}catch{}
    }
    void Export(){using var d=new SaveFileDialog{Filter="Afterdark settings (*.json)|*.json",FileName="afterdark-settings.json"};if(d.ShowDialog(this)==DialogResult.OK)try{File.WriteAllText(d.FileName,JsonSerializer.Serialize(prefs,Catalog.Json));studioStatus.Text="Settings exported.";}catch(Exception e){studioStatus.Text=e.Message;}}
    void Import(){using var d=new OpenFileDialog{Filter="Afterdark settings (*.json)|*.json"};if(d.ShowDialog(this)==DialogResult.OK)try{if(new FileInfo(d.FileName).Length>262144)throw new Exception("Settings file is too large.");prefs=catalog.Clean(JsonSerializer.Deserialize<Preferences>(File.ReadAllText(d.FileName),Catalog.Json));Commit("Settings imported.");Populate();}catch(Exception e){studioStatus.Text="Import failed: "+e.Message;}}
    void DesktopIcon()
    {
        object? shellObj=null;object? shortcutObj=null;
        try{
            var path=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),Program.Name+" Native.lnk");
            if(!File.Exists(path)){studioStatus.Text="Install the app with Setup.exe to create its desktop shortcut.";return;}
            shellObj=Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell")!);dynamic shell=shellObj!;shortcutObj=shell.CreateShortcut(path);dynamic link=shortcutObj!;
            if(!string.Equals(Path.GetFullPath((string)link.TargetPath),Path.GetFullPath(Environment.ProcessPath!),StringComparison.OrdinalIgnoreCase))throw new Exception("Shortcut target differs; no changes made.");
            link.IconLocation=catalog.IconPath(prefs.Icon)+",0";link.Save();studioStatus.Text="Afterdark desktop icon updated.";
        }catch(Exception e){studioStatus.Text="Shortcut could not be updated: "+e.Message;}
        finally{if(shortcutObj!=null&&Marshal.IsComObject(shortcutObj))Marshal.FinalReleaseComObject(shortcutObj);if(shellObj!=null&&Marshal.IsComObject(shellObj))Marshal.FinalReleaseComObject(shellObj);}
    }
    void Measure(){using var p=Process.GetCurrentProcess();p.Refresh();memory.Text=$"RAM: {p.WorkingSet64/1048576.0:F1} MB\nPrivate: {p.PrivateMemorySize64/1048576.0:F1} MB";}
    void Launch(string target){try{Process.Start(new ProcessStartInfo(target){UseShellExecute=true});status.Text="Spotify opened. Start playback in the official client if needed.";}catch{status.Text="Spotify could not be opened. Install or open the official Spotify app, then refresh.";}}
    void OnUi(Action a){if(IsDisposed||!IsHandleCreated)return;try{BeginInvoke(a);}catch(InvalidOperationException){}}
    async Task Connect()
    {
        if(commandBusy)return;
        try{
            if(manager==null){manager=await GlobalSystemMediaTransportControlsSessionManager.RequestAsync();manager.SessionsChanged+=ManagerChanged;}
            SelectSession();
        }catch(Exception e){status.Text="Windows media controls unavailable: "+e.Message;}
    }
    void ManagerChanged(GlobalSystemMediaTransportControlsSessionManager sender,SessionsChangedEventArgs args)=>OnUi(SelectSession);
    void SelectSession()
    {
        if(manager==null)return;
        try{
            var sessions=manager.GetSessions().Where(s=>SpotifySession.IsSpotify(s.SourceAppUserModelId)).ToArray();
            var selected=sessions.FirstOrDefault(s=>s.GetPlaybackInfo().PlaybackStatus==GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing)??sessions.FirstOrDefault();
            if(!ReferenceEquals(selected,media)){Detach();media=selected;if(media!=null){media.MediaPropertiesChanged+=MediaChanged;media.PlaybackInfoChanged+=PlaybackChanged;media.TimelinePropertiesChanged+=TimelineChanged;}}
            _=RefreshSession();
        }catch(Exception e){status.Text="Unable to read Spotify session: "+e.Message;}
    }
    void Detach(){if(media!=null){media.MediaPropertiesChanged-=MediaChanged;media.PlaybackInfoChanged-=PlaybackChanged;media.TimelinePropertiesChanged-=TimelineChanged;media=null;}}
    void MediaChanged(GlobalSystemMediaTransportControlsSession sender,MediaPropertiesChangedEventArgs args)=>OnUi(()=>_ = RefreshSession());
    void PlaybackChanged(GlobalSystemMediaTransportControlsSession sender,PlaybackInfoChangedEventArgs args)=>OnUi(PlaybackState);
    void TimelineChanged(GlobalSystemMediaTransportControlsSession sender,TimelinePropertiesChangedEventArgs args)=>OnUi(ReadTimeline);
    async Task RefreshSession()
    {
        if(refreshing){refreshAgain=true;return;}refreshing=true;
        try{
            if(media==null){status.Text="No Spotify media session. Open normal Spotify and start a song.";track.Text="No active Spotify session";artist.Text=album.Text="";coverKey=null;cover.SetImage(null);playing=false;previous.Enabled=next.Enabled=play.Enabled=seek.Enabled=false;timelineLabel.Text="0:00 / 0:00";SetClock();return;}
            var s=media;var props=await s.TryGetMediaPropertiesAsync();if(!ReferenceEquals(s,media)||IsDisposed)return;
            track.Text=string.IsNullOrWhiteSpace(props.Title)?"Spotify":props.Title;artist.Text=props.Artist??"";album.Text=props.AlbumTitle??"";
            status.Text="Connected to Spotify";PlaybackState();ReadTimeline();
            var key=props.Title+"\n"+props.Artist+"\n"+props.AlbumTitle;
            if(coverKey!=key){coverKey=key;cover.SetImage(null);var art=await ReadArtwork(props.Thumbnail);if(!IsDisposed&&ReferenceEquals(s,media)&&coverKey==key)cover.SetImage(art);else art?.Dispose();}
        }catch(Exception e){status.Text="Spotify session unavailable: "+e.Message;}
        finally{refreshing=false;if(refreshAgain){refreshAgain=false;_ = RefreshSession();}}
    }
    static async Task<Image?> ReadArtwork(IRandomAccessStreamReference? thumbnail)
    {
        if(thumbnail==null)return null;
        try{
            using var stream=await thumbnail.OpenReadAsync();if(stream.Size==0||stream.Size>8*1024*1024)return null;
            using var reader=new DataReader(stream.GetInputStreamAt(0));
            uint count=await reader.LoadAsync((uint)stream.Size);if(count!=stream.Size)return null;
            byte[] bytes=new byte[count];reader.ReadBytes(bytes);using var buffer=new MemoryStream(bytes);
            using var source=Image.FromStream(buffer,false,true);if(source.Width<1||source.Height<1||source.Width>4096||source.Height>4096)return null;
            double scale=Math.Min(1,640.0/Math.Max(source.Width,source.Height));var bitmap=new Bitmap(Math.Max(1,(int)(source.Width*scale)),Math.Max(1,(int)(source.Height*scale)));
            using var g=Graphics.FromImage(bitmap);g.InterpolationMode=InterpolationMode.HighQualityBicubic;g.DrawImage(source,0,0,bitmap.Width,bitmap.Height);return bitmap;
        }catch{return null;}
    }
    void PlaybackState()
    {
        try{if(media==null)return;var info=media.GetPlaybackInfo();playing=info.PlaybackStatus==GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing;play.Text=playing?"Pause":"Play";var c=info.Controls;play.Enabled=!commandBusy&&(playing?c.IsPauseEnabled:c.IsPlayEnabled);previous.Enabled=!commandBusy&&c.IsPreviousEnabled;next.Enabled=!commandBusy&&c.IsNextEnabled;seek.Enabled=!commandBusy&&c.IsPlaybackPositionEnabled&&end>start;playbackRate=info.PlaybackRate??1;ReadTimeline();SetClock();}catch{}
    }
    void ReadTimeline(){try{if(media==null)return;var t=media.GetTimelineProperties();start=t.StartTime;end=t.EndTime;position=t.Position;lastUpdate=t.LastUpdatedTime;seek.Enabled=!commandBusy&&media.GetPlaybackInfo().Controls.IsPlaybackPositionEnabled&&end>start;UpdateTimeline();SetClock();}catch{}}
    void SetClock(){if(!IsDisposed&&!studioOpen&&playing&&end>start&&WindowState!=FormWindowState.Minimized&&Visible)clock.Start();else clock.Stop();}
    void UpdateTimeline(){if(dragging||end<=start){if(end<=start)timelineLabel.Text="Timeline unavailable";return;}var current=position;if(playing&&lastUpdate!=default)current+=TimeSpan.FromSeconds(Math.Max(0,(DateTimeOffset.UtcNow-lastUpdate).TotalSeconds)*playbackRate);current=TimeSpan.FromTicks(Math.Clamp(current.Ticks,start.Ticks,end.Ticks));seek.Value=(int)Math.Clamp(1000*(current-start).TotalSeconds/(end-start).TotalSeconds,0,1000);timelineLabel.Text=$"{Format(current-start)} / {Format(end-start)}";}
    static string Format(TimeSpan t)=>$"{(int)t.TotalMinutes}:{t.Seconds:00}";
    async Task SeekTo(){if(!seek.Enabled||end<=start)return;long ticks=start.Ticks+(long)((end-start).Ticks*(seek.Value/1000.0));await Command(async s=>await s.TryChangePlaybackPositionAsync(ticks));}
    async Task Command(Func<GlobalSystemMediaTransportControlsSession,Task<bool>> action)
    {
        if(media==null||commandBusy)return;var s=media;commandBusy=true;PlaybackState();
        try{bool ok=await action(s);if(!ok)status.Text="Spotify did not accept that media command.";}
        catch(Exception e){status.Text="Playback control unavailable: "+e.Message;}
        finally{commandBusy=false;PlaybackState();}
    }
}
