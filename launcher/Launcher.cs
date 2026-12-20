using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Reflection;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;

[assembly: AssemblyVersion("0.3.0.0")]

public class Asset {
    public string name, browser_download_url, digest, state;
    public long size;
}
public class Release {
    public string tag_name;
    public bool draft, prerelease;
    public Asset[] assets;
    public const string Root = "https://github.com/godotengine/godot-builds/releases/";
    public const string Api = "https://api.github.com/repos/godotengine/godot-builds/releases?per_page=50";
    public static Version Parse(string tag) {
        if (!Regex.IsMatch(tag ?? "", @"^[1-9]\d{0,4}\.\d{1,5}(\.\d{1,5})?-stable\z")) return null;
        return new Version(tag.Split('-')[0]);
    }
    public Asset FileAsset() {
        var file = "Godot_v" + tag_name + "_win64.exe.zip";
        return (assets ?? new Asset[0]).FirstOrDefault(a => a != null && a.name == file &&
            a.state == "uploaded" && a.size > 0 && a.size < int.MaxValue &&
            a.browser_download_url == Root + "download/" + tag_name + "/" + file);
    }
    public static Release Latest(string json, Version current) {
        var list = new JavaScriptSerializer {MaxJsonLength=16000000}.Deserialize<Release[]>(json);
        if (list == null || !list.Any(r => r != null && r.assets != null)) throw new InvalidDataException();
        return list.Where(r => r != null && !r.draft && !r.prerelease && Parse(r.tag_name) > current &&
            r.FileAsset() != null).OrderByDescending(r => Parse(r.tag_name)).FirstOrDefault();
    }
    public bool VerifiedSource() {
        return FileAsset()!=null && Regex.IsMatch(FileAsset().digest ?? "", @"^sha256:[a-fA-F0-9]{64}\z");
    }
}
public class Preferences {
    public bool Online = true;
    public string DefaultEditor;
    public List<string> Editors = new List<string>();
    public Dictionary<string,string> Projects = new Dictionary<string,string>();
    public string Language = CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "fr" ? "fr" : "en";
}
public class Editor {
    public string Path;
    public Version Number;
    public override string ToString() { return "Godot " + Number + "   ·   Standard"; }
    public static Editor Read(string path) {
        if (!File.Exists(path) || !Regex.IsMatch(System.IO.Path.GetFileName(path),@"^Godot_v[0-9.]+-stable_win64\.exe\z")) return null;
        var meta = FileVersionInfo.GetVersionInfo(path);
        if (meta.ProductName != "Godot Engine") return null;
        var number = Release.Parse(System.IO.Path.GetFileName(path).Substring(7).Replace("_win64.exe",""));
        if (number == null || meta.ProductVersion != number + ".stable.official") return null;
        return new Editor {Path=path,Number=number};
    }
    public ProcessStartInfo Command(string project) {
        var args = String.IsNullOrEmpty(project) ? "--project-manager" : "--editor "+Quote(project);
        return new ProcessStartInfo(Path,args) {UseShellExecute=false,WorkingDirectory=System.IO.Path.GetDirectoryName(Path)};
    }
    public static string Quote(string s) {return "\"" + s + "\"";}
}
class Launcher : Form {
    static readonly string Home = Path.Combine(Environment.GetEnvironmentVariable("LOCALAPPDATA") ??
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"GodotUpdate");
    static readonly string Config = Path.Combine(Home,"launcher.json");
    static readonly JavaScriptSerializer Json = new JavaScriptSerializer();
    static readonly HttpClient Http = new HttpClient {Timeout=TimeSpan.FromMinutes(8)};
    readonly Preferences prefs;
    readonly ComboBox editors = new ComboBox(), projects = new ComboBox();
    readonly CheckBox online = new CheckBox();
    readonly Label state = new Label(), path = new Label();
    readonly Button check = new Button(), launch = new Button(), install = new Button(), add = new Button(), browse = new Button(), lang = new Button();
    readonly ProgressBar progress = new ProgressBar();
    readonly Color mint = Color.FromArgb(87,228,206), navy = Color.FromArgb(16,29,52);
    CancellationTokenSource active;
    Release offer;
    bool installing, quick;
    Editor Selected { get {return editors.SelectedItem as Editor;} }
    string Project { get {return projects.SelectedIndex > 0 ? projects.Text : null;} }
    string T(string fr,string en) {return prefs.Language=="fr" ? fr : en;}

    static Launcher() {
        ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12;
        Http.DefaultRequestHeaders.UserAgent.ParseAdd("Godot-Update/0.3.0");
    }
    [STAThread] static void Main(string[] args) {
        Application.EnableVisualStyles();
        try {
            Directory.CreateDirectory(Home);
            var p = File.Exists(Config) ? Json.Deserialize<Preferences>(File.ReadAllText(Config)) : new Preferences();
            Application.Run(new Launcher(p,args.Contains("--quick")));
        } catch(Exception e) {MessageBox.Show(e.Message + "\n" + Config,"Godot Update");}
    }
    void Save() {
        try {
            string file=Config+"."+Guid.NewGuid().ToString("N");
            File.WriteAllText(file,Json.Serialize(prefs));
            if(File.Exists(Config)) File.Replace(file,Config,null); else File.Move(file,Config);
        } catch(Exception e) {MessageBox.Show(e.Message,"Godot Update");}
    }
    void Place(Control c,string text,int x,int y,int w,int h) {
        c.SetBounds(x,y,w,h);
        c.Text=text; c.ForeColor=ForeColor; c.BackColor=BackColor;
        Controls.Add(c);
        if(c is ComboBox){
            var box=(ComboBox)c; box.DropDownStyle=ComboBoxStyle.DropDownList;
            box.BackColor=Color.FromArgb(35,56,86); box.FlatStyle=FlatStyle.Flat; box.DropDownWidth=610;
        }
        if(c is Button) {
            var b=(Button)c; b.FlatStyle=FlatStyle.Flat; b.FlatAppearance.BorderSize=0;
            b.BackColor=Color.FromArgb(40,64,96); b.Cursor=Cursors.Hand;
        }
    }
    public Launcher(Preferences p,bool fast=false) {
        quick=fast;
        prefs=p;
        Text="Godot Update  ·  0.3.0";
        BackColor=navy; ForeColor=Color.White; Font=new Font("Segoe UI",10);
        AutoScaleDimensions=new SizeF(96,96); AutoScaleMode=AutoScaleMode.Dpi;
        ClientSize=new Size(694,490); FormBorderStyle=FormBorderStyle.FixedSingle;
        StartPosition=FormStartPosition.CenterScreen; MaximizeBox=false;
        var brand=new Label(); Place(brand,"FRED'S CORNER     /     WINDOWS x64",30,20,500,24);brand.ForeColor=mint;
        var title=new Label(); Place(title,"Godot Update",27,43,500,50);title.Font=new Font(Font.FontFamily,23,FontStyle.Bold);
        Place(lang,p.Language=="fr"?"EN":"FR",610,25,54,32);
        lang.Click+=(s,e)=>{p.Language=p.Language=="fr"?"en":"fr";Save();Application.Restart();};
        Place(new Label(),T("Destination","Destination"),30,107,420,24);
        Place(projects,"",30,134,478,32);
        Place(browse,T("Projet…","Project…"),520,131,144,33);
        Place(new Label(),T("Version de Godot","Godot version"),30,182,420,24);
        Place(editors,"",30,209,478,32);
        Place(add,T("Ajouter…","Add…"),520,206,144,33);
        Place(path,"",30,246,634,43);path.ForeColor=Color.LightSteelBlue;
        Place(online,T("Rechercher les mises à jour sur GitHub au démarrage","Check GitHub for updates at launch"),30,291,630,27);
        online.Checked=p.Online;
        Place(state,"",30,328,634,49);state.ForeColor=mint;
        Place(progress,"",30,382,634,5);progress.Visible=false;
        Place(check,T("Vérifier","Check now"),30,410,146,49);
        Place(install,T("Installer","Install"),187,410,212,49);
        Place(launch,"",410,410,254,49); launch.BackColor=mint;launch.ForeColor=navy;
        projects.Items.Add(T("Gestionnaire de projets","Project Manager"));
        foreach(var f in p.Projects.Keys.Where(File.Exists))projects.Items.Add(f);
        projects.SelectedIndex=0;
        var downloads=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),"Downloads");
        var paths=new List<string>(p.Editors);
        if(Directory.Exists(downloads)){
            foreach(var dir in Directory.GetDirectories(downloads,"Godot_v*-stable_win64.exe"))
                paths.Add(Path.Combine(dir,Path.GetFileName(dir)));
        }
        foreach(var ed in paths.Distinct(StringComparer.OrdinalIgnoreCase).Select(Editor.Read).Where(x=>x!=null).OrderByDescending(x=>x.Number))
            editors.Items.Add(ed);
        editors.SelectedIndexChanged+=(s,e)=>RefreshChoice();
        projects.SelectedIndexChanged+=(s,e)=>Choose();
        online.CheckedChanged+=(s,e)=>{p.Online=online.Checked;Save();};
        browse.Click+=(s,e)=>Pick(true);add.Click+=(s,e)=>Pick(false);
        check.Click+=async(s,e)=>{quick=false;if(active!=null)active.Cancel();else await Check();};
        launch.Click+=(s,e)=>StartEditor();
        install.Click+=async(s,e)=>await Install();
        FormClosing+=(s,e)=>{if(installing)e.Cancel=true;else if(active!=null)active.Cancel();};
        Choose();
        Shown+=async(s,e)=>{
            if(Selected==null)return;
            // Only quick-launch an editor explicitly chosen by the user.
            if(Selected.Path!=p.DefaultEditor)quick=false;
            if(p.Online)await Check();
            if(IsDisposed || !quick)return;
            if(offer==null){ StartEditor();return; }
            if(offer.VerifiedSource())await Install();
            else MessageBox.Show(state.Text,Text);
            if(!IsDisposed && quick)StartEditor();
        };
    }
    void Choose() {
        string wanted=prefs.DefaultEditor;
        if(Project!=null)prefs.Projects.TryGetValue(Project,out wanted);
        var match=editors.Items.Cast<Editor>().FirstOrDefault(ed=>ed.Path==wanted);
        editors.SelectedItem=match ?? editors.Items.Cast<Editor>().FirstOrDefault();
        RefreshChoice();
        if(match==null && wanted!=null)state.Text=T("Version mémorisée introuvable. Vérifie ton choix.","Saved editor missing. Check the selected version.");
    }
    void RefreshChoice() {
        offer=null;install.Enabled=false;install.Text=T("Installer","Install");
        path.Text=Selected==null?"":Selected.Path;
        state.Text=Selected==null?T("Ajoute un exécutable Godot Standard officiel.","Add an official Godot Standard executable."):"";
        launch.Text=Project==null?T("Ouvrir Godot","Open Godot"):T("Ouvrir ce projet","Open project");
        launch.Enabled=check.Enabled=Selected!=null;
    }
    void Pick(bool project) {
        using(var dialog=new OpenFileDialog()){
            dialog.Filter=project?"Godot|project.godot":"Godot Standard|Godot_v*-stable_win64.exe";
            if(dialog.ShowDialog()!=DialogResult.OK)return;
            var file=dialog.FileName;
            if(project){
                if(Path.GetFileName(file)!="project.godot")return;
                if(!projects.Items.Contains(file))projects.Items.Add(file);
                projects.SelectedItem=file;
            }else{
                var ed=Editor.Read(file);
                if(ed==null){MessageBox.Show(T("Exécutable Standard non reconnu.","Unrecognized Standard executable."));return;}
                Register(ed);
            }
        }
    }
    void Register(Editor ed) {
        if(!prefs.Editors.Contains(ed.Path))prefs.Editors.Add(ed.Path);
        var old=editors.Items.Cast<Editor>().FirstOrDefault(x=>x.Path==ed.Path);
        if(old==null)editors.Items.Add(ed);
        editors.SelectedItem=old??ed;
        Save();
    }
    void StartEditor() {
        try {
            if(Project!=null){
                if(!File.Exists(Project))throw new FileNotFoundException(Project);
                if(MessageBox.Show(Project+"\n\n"+Selected+"\n"+T("Sauvegarde le projet avant toute migration. Continuer ?","Back up the project before any migration. Continue?"),Text,MessageBoxButtons.YesNo,MessageBoxIcon.Question,MessageBoxDefaultButton.Button2)!=DialogResult.Yes)return;
            }
            var verified=Editor.Read(Selected.Path);
            if(verified==null || verified.Number!=Selected.Number)throw new InvalidDataException(Selected.Path);
            Process.Start(Selected.Command(Project));
            if(!prefs.Editors.Contains(Selected.Path))prefs.Editors.Add(Selected.Path);
            if(Project==null)prefs.DefaultEditor=Selected.Path;else prefs.Projects[Project]=Selected.Path;
            Save();Close();
        }catch(Exception e){MessageBox.Show(e.Message,Text);}
    }

    void Busy(bool busy){
        projects.Enabled=editors.Enabled=online.Enabled=add.Enabled=browse.Enabled=lang.Enabled=!busy;
        launch.Enabled=Selected!=null && !installing;
        check.Enabled=true;
        check.Text=busy?T("Annuler","Cancel"):T("Vérifier","Check now");
        install.Enabled=!busy && offer!=null && offer.VerifiedSource();
        if(!busy){progress.Visible=false; active.Dispose();active=null;}
    }
    public static async Task<Release> Query(Version current,CancellationToken ct){
        using(var response=await Http.GetAsync(Release.Api,ct)){
            response.EnsureSuccessStatusCode();
            return Release.Latest(await response.Content.ReadAsStringAsync(),current);
        }
    }
    public static async Task Download(Asset asset,string dir,CancellationToken ct,Action<int> report){
            using(var response=await Http.GetAsync(asset.browser_download_url,HttpCompletionOption.ResponseHeadersRead,ct)){
                response.EnsureSuccessStatusCode();
                using(var source=await response.Content.ReadAsStreamAsync())
                using(var dest=File.Open(Path.Combine(dir,"godot.zip"),FileMode.CreateNew)){
                    byte[] data=new byte[131072];int count;
                    while((count=await source.ReadAsync(data,0,data.Length,ct))>0){
                        if(dest.Length+count>asset.size)throw new InvalidDataException("ZIP size");
                        await dest.WriteAsync(data,0,count,ct);
                        int pct=(int)(100*dest.Length/asset.size);
                        if(report!=null)report(pct);
                    }
                }
            }
    }
    async Task Check(){
        active=new CancellationTokenSource();
        active.CancelAfter(14000);offer=null;Busy(true);
        state.Text=T("Vérification des versions stables…","Checking stable releases…");
        try{
            offer=await Query(Selected.Number,active.Token);
            if(offer==null)state.Text=T("Aucune version stable plus récente trouvée.","No newer stable release found.");
            else if(!offer.VerifiedSource())state.Text=T("Empreinte absente. Installation bloquée.","Missing digest. Installation blocked.");
            else{
                state.Text="Godot "+offer.tag_name+T(" disponible. Conserver l’ancienne version et installer la nouvelle ?"," available. Keep the current version and install the new one?");
                install.Text=T("Installer ","Install ")+Release.Parse(offer.tag_name);
            }
        }catch(Exception e){
            if(!IsDisposed)state.Text=T("Vérification indisponible. Godot reste accessible. ","Check unavailable. Godot can still launch. ")+e.Message;
        }finally{if(!IsDisposed)Busy(false);}
    }
    public static string Prepare(string dir, Release release,string destination){
        if(!release.VerifiedSource() || Release.Parse(release.tag_name)==null)throw new InvalidDataException();
        var zip=Path.Combine(dir,"godot.zip");
        if(new FileInfo(zip).Length!=release.FileAsset().size)throw new InvalidDataException("ZIP size");
        var script=Path.Combine(dir,"install.ps1");
        using(var src=Assembly.GetExecutingAssembly().GetManifestResourceStream("install.ps1"))
        using(var output=File.Open(script,FileMode.CreateNew))src.CopyTo(output);
        var log=Path.Combine(dir,"install.log");
        var args="-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "+Editor.Quote(script)+
            " -PrepareOnly -Archive "+Editor.Quote(zip)+" -Sha256 "+release.FileAsset().digest.Substring(7)+
            " -Version "+release.tag_name+" -Edition standard -EditorPid 0 -Project "+Editor.Quote(dir)+
            " -Log "+Editor.Quote(log)+" -InstallRoot "+Editor.Quote(destination);
        var ps=Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\powershell.exe");
        using(var process=Process.Start(new ProcessStartInfo(ps,args){UseShellExecute=false,CreateNoWindow=true})){
            process.WaitForExit();
            string last=File.Exists(log)?File.ReadAllLines(log).LastOrDefault():"PowerShell";
            if(process.ExitCode!=0 || String.IsNullOrEmpty(last) || !last.StartsWith("READY "))throw new InvalidDataException(last);
            return last.Substring(6);
        }
    }
    async Task Install(){
        var asset=offer.FileAsset();
        string question=Selected+"  →  Godot "+offer.tag_name+" · "+asset.size/1048576+" MB\n\n"+
            T("Télécharger depuis GitHub et installer avec PowerShell dans un nouveau dossier ?","Download from GitHub and install with PowerShell in a new folder?")+
            "\n"+Path.Combine(Home,"versions");
        if(MessageBox.Show(question,Text,MessageBoxButtons.YesNo,MessageBoxIcon.Question,MessageBoxDefaultButton.Button2)!=DialogResult.Yes)return;
        active=new CancellationTokenSource();installing=true;Busy(true);
        var dir=Path.Combine(Home,Guid.NewGuid().ToString("N"));
        try{
            Directory.CreateDirectory(dir);
            progress.Value=0;progress.Visible=true;
            var ct=active.Token; active.CancelAfter(TimeSpan.FromMinutes(10));
            await Download(asset,dir,ct,pct=>{
                if(progress.Value!=pct){
                    progress.Value=pct;
                    state.Text=T("Téléchargement ","Downloading ")+pct+" %";
                }
            });
            ct.ThrowIfCancellationRequested();
            check.Enabled=false;
            state.Text=T("Contrôle SHA-256 et installation…","Checking SHA-256 and installing…");
            string exe=await Task.Run(()=>Prepare(dir,offer,Path.Combine(Home,"versions")));
            var ed=Editor.Read(exe);
            if(ed==null)throw new InvalidDataException(exe);
            Register(ed);
            state.Text=T("Installation terminée. Ancienne version conservée.","Installed. Previous editor preserved.");
        }catch(Exception e){quick=false;state.Text=e is OperationCanceledException?T("Téléchargement annulé.","Download canceled."):e.Message;}
        finally{
            try{foreach(string file in new[]{"godot.zip","install.log","install.ps1"})File.Delete(Path.Combine(dir,file));Directory.Delete(dir);}
            catch(IOException){}catch(UnauthorizedAccessException){}
            installing=false;Busy(false);
        }
    }
}
