using System.Diagnostics;
using System.Drawing;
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
            using var mutex = new Mutex(true, "Local\\Afterdark-"+Folder, out bool first);
            if (!first) return 0;
            ApplicationConfiguration.Initialize();
            Application.Run(new PlayerForm(catalog));
            return 0;
        }
        catch (Exception e) {
            if (args.Contains("--self-test")) { Console.Error.WriteLine(e); return 1; }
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
internal sealed class PlayerForm : Form
{
    readonly Catalog catalog;
    Preferences prefs;
    readonly TabControl tabs=new(){Dock=DockStyle.Fill};
    readonly TabPage player=new("Now playing"),studio=new("Theme studio");
    readonly Label status=new(){AutoSize=true,MaximumSize=new Size(950,0)};
    readonly Label track=new(){AutoSize=true,Font=new Font("Segoe UI",26,FontStyle.Bold),MaximumSize=new Size(810,0),Text="No active Spotify session"};
    readonly Label artist=new(){AutoSize=true,Font=new Font("Segoe UI",13),MaximumSize=new Size(810,0)};
    readonly Label album=new(){AutoSize=true,MaximumSize=new Size(810,0)};
    readonly Label timelineLabel=new(){AutoSize=true,Text="0:00 / 0:00"};
    readonly TrackBar seek=new(){Minimum=0,Maximum=1000,TickStyle=TickStyle.None,Dock=DockStyle.Fill,Enabled=false};
    readonly Button previous=new(){Text="Previous",Enabled=false},play=new(){Text="Play",Enabled=false},next=new(){Text="Next",Enabled=false};
    readonly TextBox uriInput=new(){PlaceholderText="Paste a Spotify track, album or playlist link",Dock=DockStyle.Fill};
    readonly Label memory=new(){AutoSize=true};
    readonly TextBox search=new(){PlaceholderText="Search themes or icons",Dock=DockStyle.Fill};
    readonly ComboBox collection=new(){DropDownStyle=ComboBoxStyle.DropDownList,Dock=DockStyle.Fill};
    readonly ComboBox mode=new(){DropDownStyle=ComboBoxStyle.DropDownList,Dock=DockStyle.Fill};
    readonly CheckBox onlyFav=new(){Text="Favourites only",AutoSize=true},enabled=new(){Text="Apply selected theme",AutoSize=true};
    readonly ListBox list=new(){Dock=DockStyle.Fill,IntegralHeight=false};
    readonly Label previewName=new(){AutoSize=true,Font=new Font("Segoe UI",14,FontStyle.Bold),MaximumSize=new Size(390,0)};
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
    internal PlayerForm(Catalog c)
    {
        catalog=c;prefs=c.LoadPrefs();
        Text=Program.Name+"  ·  Native";MinimumSize=new Size(800,610);Size=new Size(960,710);StartPosition=FormStartPosition.CenterScreen;
        Font=new Font("Segoe UI",10);AutoScaleMode=AutoScaleMode.Dpi;
        var outer=new TableLayoutPanel(){Dock=DockStyle.Fill,RowCount=2,ColumnCount=1,Padding=new Padding(16)};
        outer.RowStyles.Add(new RowStyle(SizeType.Absolute,54));outer.RowStyles.Add(new RowStyle(SizeType.Percent,100));
        var heading=new Label(){Text=Program.Name,Font=new Font("Segoe UI",19,FontStyle.Bold),AutoSize=true,Anchor=AnchorStyles.Left};
        outer.Controls.Add(heading);outer.Controls.Add(tabs);Controls.Add(outer);tabs.TabPages.Add(player);tabs.TabPages.Add(studio);
        BuildPlayer();BuildStudio();ApplyTheme();Populate();
        clock.Tick+=(_,_)=>UpdateTimeline();
        Shown+=async(_,_)=>await Connect();
        Resize+=(_,_)=>SetClock();
    }
    static Button Btn(string text,Action action){var b=new Button{Text=text,AutoSize=true,MinimumSize=new Size(92,34),Margin=new Padding(4),FlatStyle=FlatStyle.Flat};b.Click+=(_,_)=>action();return b;}
    static FlowLayoutPanel Row(params Control[] controls){var p=new FlowLayoutPanel{AutoSize=true,AutoSizeMode=AutoSizeMode.GrowAndShrink,Dock=DockStyle.Top,WrapContents=true,Margin=new Padding(0,4,0,4)};p.Controls.AddRange(controls);return p;}
    static TableLayoutPanel Vertical(){var p=new TableLayoutPanel{Dock=DockStyle.Fill,ColumnCount=1,AutoScroll=true,Padding=new Padding(16)};p.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));return p;}
    static void Add(TableLayoutPanel p,Control control){int row=p.RowCount++;p.RowStyles.Add(new RowStyle(SizeType.AutoSize));control.Margin=new Padding(3,7,3,7);p.Controls.Add(control,0,row);}
    void BuildPlayer()
    {
        var p=Vertical();player.Controls.Add(p);
        Add(p,status);Add(p,track);Add(p,artist);Add(p,album);Add(p,seek);Add(p,timelineLabel);
        foreach(var b in new[]{previous,play,next}){b.AutoSize=true;b.MinimumSize=new Size(112,38);b.FlatStyle=FlatStyle.Flat;}
        Add(p,Row(previous,play,next,Btn("Refresh session",()=>_ = Connect())));
        Add(p,Row(Btn("Open Spotify",()=>Launch("spotify:")),Btn("Measure app RAM",Measure)));
        Add(p,memory);
        Add(p,new Label{Text="Open Spotify content in the official client",AutoSize=true});
        var linkrow=new TableLayoutPanel{AutoSize=true,Dock=DockStyle.Top,ColumnCount=2};linkrow.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));linkrow.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));linkrow.Controls.Add(uriInput,0,0);linkrow.Controls.Add(Btn("Open link",()=>{if(SpotifySession.TryUri(uriInput.Text,out var u))Launch(u);else status.Text="Paste a valid open.spotify.com content link or Spotify URI."; }),1,0);Add(p,linkrow);
        Add(p,new Label{Text="The native Spotify app handles playback, login and library browsing. Afterdark only controls its Windows media session.",AutoSize=true,MaximumSize=new Size(810,0)});
        previous.Click+=async(_,_)=>await Command(async s=>await s.TrySkipPreviousAsync());
        next.Click+=async(_,_)=>await Command(async s=>await s.TrySkipNextAsync());
        play.Click+=async(_,_)=>await Command(async s=>playing?await s.TryPauseAsync():await s.TryPlayAsync());
        seek.MouseDown+=(_,_)=>dragging=true;
        seek.MouseUp+=async(_,_)=>{dragging=false;await SeekTo();};
        seek.KeyUp+=async(_,e)=>{if(e.KeyCode is Keys.Left or Keys.Right or Keys.Home or Keys.End or Keys.PageUp or Keys.PageDown)await SeekTo();};
    }
    void BuildStudio()
    {
        var panel=new TableLayoutPanel{Dock=DockStyle.Fill,Padding=new Padding(10),ColumnCount=2,RowCount=1};panel.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,54));panel.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,46));studio.Controls.Add(panel);
        var left=new TableLayoutPanel{Dock=DockStyle.Fill,ColumnCount=1,RowCount=5};left.RowStyles.Add(new RowStyle(SizeType.AutoSize));left.RowStyles.Add(new RowStyle(SizeType.AutoSize));left.RowStyles.Add(new RowStyle(SizeType.AutoSize));left.RowStyles.Add(new RowStyle(SizeType.AutoSize));left.RowStyles.Add(new RowStyle(SizeType.Percent,100));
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
        mode.SelectedIndexChanged+=(_,_)=>Populate();collection.SelectedIndexChanged+=(_,_)=>Populate();search.TextChanged+=(_,_)=>Populate();onlyFav.CheckedChanged+=(_,_)=>Populate();list.SelectedIndexChanged+=(_,_)=>Preview();list.DoubleClick+=(_,_)=>Pick();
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
        var old=iconPreview.Image;iconPreview.Image=null;old?.Dispose();
        if(t!=null&&Icons){try{using var icon=new Icon(catalog.IconPath(t.Id),64,64);iconPreview.Image=icon.ToBitmap();}catch{}}
    }
    void Pick(){if(list.SelectedItem is not Theme t)return;if(Icons)prefs.Icon=t.Id;else{prefs.Theme=t.Id;prefs.Enabled=true;prefs.Custom.Clear();}Commit(t.Name+" applied.");}
    void ToggleFavorite(){if(list.SelectedItem is not Theme t)return;if(!Favs.Remove(t.Id))Favs.Add(t.Id);Commit("Favourites saved.");Populate();}
    void Custom(string key,int i){using var dialog=new ColorDialog{Color=catalog.Palette(prefs)[i],FullOpen=true};if(dialog.ShowDialog(this)==DialogResult.OK){var c=dialog.Color;prefs.Custom[key]=$"#{c.R:X2}{c.G:X2}{c.B:X2}";prefs.Enabled=true;Commit("Custom colour applied.");}}
    void Commit(string message){prefs=catalog.Clean(prefs);try{catalog.Save(prefs);studioStatus.Text=message;}catch(Exception e){studioStatus.Text="Settings could not be saved: "+e.Message;}ApplyTheme();Preview();}
    void ApplyTheme()
    {
        var colors=catalog.Palette(prefs);var bg=colors[0];var panel=colors[1];var accent=colors[2];var edge=colors[3];
        void Walk(Control parent){foreach(Control c in parent.Controls){if(swatches.Contains(c))continue;if(c is Button b){b.BackColor=panel;b.ForeColor=Catalog.Text(panel);b.FlatAppearance.BorderColor=edge;b.FlatAppearance.MouseOverBackColor=edge;}else if(c is TextBox or ComboBox or ListBox){c.BackColor=panel;c.ForeColor=Catalog.Text(panel);}else if(c is Panel or Label or CheckBox){c.BackColor=bg;c.ForeColor=Catalog.Text(bg);}Walk(c);}}
        BackColor=bg;ForeColor=Catalog.Text(bg);Walk(this);play.BackColor=accent;play.ForeColor=Catalog.Text(accent);play.FlatAppearance.MouseOverBackColor=accent;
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
    void Measure(){using var p=Process.GetCurrentProcess();p.Refresh();memory.Text=$"Afterdark working set: {p.WorkingSet64/1048576.0:F1} MB · private bytes: {p.PrivateMemorySize64/1048576.0:F1} MB. Spotify is separate.";}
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
            if(media==null){status.Text="No Spotify media session. Open normal Spotify and start a song.";track.Text="No active Spotify session";artist.Text=album.Text="";playing=false;previous.Enabled=next.Enabled=play.Enabled=seek.Enabled=false;timelineLabel.Text="0:00 / 0:00";SetClock();return;}
            var s=media;var props=await s.TryGetMediaPropertiesAsync();if(!ReferenceEquals(s,media)||IsDisposed)return;
            track.Text=string.IsNullOrWhiteSpace(props.Title)?"Spotify":props.Title;artist.Text=props.Artist??"";album.Text=props.AlbumTitle??"";
            status.Text="Connected to normal Spotify";PlaybackState();ReadTimeline();
        }catch(Exception e){status.Text="Spotify session unavailable: "+e.Message;}
        finally{refreshing=false;if(refreshAgain){refreshAgain=false;_ = RefreshSession();}}
    }
    void PlaybackState()
    {
        try{if(media==null)return;var info=media.GetPlaybackInfo();playing=info.PlaybackStatus==GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing;play.Text=playing?"Pause":"Play";var c=info.Controls;play.Enabled=!commandBusy&&(playing?c.IsPauseEnabled:c.IsPlayEnabled);previous.Enabled=!commandBusy&&c.IsPreviousEnabled;next.Enabled=!commandBusy&&c.IsNextEnabled;seek.Enabled=!commandBusy&&c.IsPlaybackPositionEnabled&&end>start;playbackRate=info.PlaybackRate??1;ReadTimeline();SetClock();}catch{}
    }
    void ReadTimeline(){try{if(media==null)return;var t=media.GetTimelineProperties();start=t.StartTime;end=t.EndTime;position=t.Position;lastUpdate=t.LastUpdatedTime;seek.Enabled=!commandBusy&&media.GetPlaybackInfo().Controls.IsPlaybackPositionEnabled&&end>start;UpdateTimeline();SetClock();}catch{}}
    void SetClock(){if(!IsDisposed&&playing&&end>start&&WindowState!=FormWindowState.Minimized&&Visible)clock.Start();else clock.Stop();}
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
