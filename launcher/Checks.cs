using System;
using System.IO;
using System.Windows.Forms;
using System.Drawing;
using System.Linq;
using System.Web.Script.Serialization;
class Checks {
    static void Check(bool test,string label){if(!test)throw new Exception(label);Console.WriteLine("OK "+label);}
    [STAThread] static void Main(string[] args) {
        Application.EnableVisualStyles();
        var r=new Release{tag_name="4.8-stable",assets=new[]{new Asset{name="Godot_v4.8-stable_win64.exe.zip",state="uploaded",size=128,digest="sha256:"+new string('a',64)}}};
        var a=r.assets[0]; a.browser_download_url=Release.Root+"download/4.8-stable/"+a.name;
        var json=new JavaScriptSerializer();
        Func<Release> latest=()=>Release.Latest(json.Serialize(new[]{r}),new Version("4.7"));
        Check(latest().VerifiedSource(),"4.7 -> 4.8");
        Check(Release.Latest(json.Serialize(new[]{r}),new Version("4.8"))==null,"same release");
        r.prerelease=true; Check(latest()==null,"prerelease");r.prerelease=false;
        a.digest=null; Check(!latest().VerifiedSource(),"no digest");
        a.browser_download_url+="?";Check(latest()==null,"foreign URL");
        a.browser_download_url=a.browser_download_url.TrimEnd('?');
        var ed=new Editor{Path=@"C:\Test\Godot.exe"};
        Check(ed.Command(null).Arguments=="--project-manager","manager");
        Check(ed.Command(@"C:\Projet démo\project.godot").Arguments=="--editor \"C:\\Projet démo\\project.godot\"","quoted path");
        foreach(var lang in new[]{"fr","en"}){
            using(var f=new Launcher(new Preferences{Language=lang,Online=false})){
                f.Show();Application.DoEvents();
                var box=f.Controls.OfType<ComboBox>().Last();
                Console.WriteLine("Detected: "+box.Items.Count);
                using(var b=new Bitmap(f.Width,f.Height)){f.DrawToBitmap(b,f.ClientRectangle);b.Save(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,lang+".png"));}
                f.Close();
            }
        }
        if(args.Length==1 && args[0]=="--live"){
            var ct=new System.Threading.CancellationTokenSource(TimeSpan.FromMinutes(5)).Token;
            var live=Launcher.Query(new Version("4.7"),ct).GetAwaiter().GetResult();
            Check(live!=null && live.VerifiedSource(),"GitHub stable catalog");
            var dir=Directory.CreateDirectory(Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString("N"))).FullName;
            try {
                Launcher.Download(live.FileAsset(),dir,ct,null).GetAwaiter().GetResult();
                using(var file=File.OpenRead(Path.Combine(dir,"godot.zip")))
                using(var hash=System.Security.Cryptography.SHA256.Create()){
                    var actual="sha256:"+BitConverter.ToString(hash.ComputeHash(file)).Replace("-","").ToLowerInvariant();
                    Check(file.Length==live.FileAsset().size && actual==live.FileAsset().digest.ToLowerInvariant(),live.tag_name+" size + SHA256");
                }
            } finally {File.Delete(Path.Combine(dir,"godot.zip"));Directory.Delete(dir);}
        }
        if(args.Length==2){
            var dir=Path.GetFullPath(args[1]);
            Directory.CreateDirectory(dir);
            File.Copy(args[0],Path.Combine(dir,"godot.zip"));
            a.size=new FileInfo(args[0]).Length;
            a.digest="sha256:a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001";
            var actual=Editor.Read(Launcher.Prepare(dir,r,Path.Combine(dir,"versions")));
            Check(actual!=null && actual.Number==new Version("4.8"),"real ZIP verified and installed");
        }
    }
}
