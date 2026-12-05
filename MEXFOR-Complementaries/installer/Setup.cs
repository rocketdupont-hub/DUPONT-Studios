using System;
using System.IO;
using System.Collections.Generic;
using System.Reflection;
using System.Diagnostics;
using System.Security.Cryptography;
using System.Windows.Forms;
using System.Drawing;
[assembly: AssemblyCompany("DUPONT Studios")]
[assembly: AssemblyProduct("MEXFOR Complementaries")]
class Installer {
    internal const string Stock = "01E9DDCC9DD45EBD494EF7B9458FCA5946A30C4FBE9C9D79DA87B3855ECDBA6E";
    internal static string Hash(byte[] bytes) {
        using(var sha=SHA256.Create()) return BitConverter.ToString(sha.ComputeHash(bytes)).Replace("-","");
    }
    internal static HashSet<string> ReadPrevious() {
        var hashes=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        using(var stream=Assembly.GetExecutingAssembly().GetManifestResourceStream("previous.txt"))
        using(var reader=new StreamReader(stream)) {
            string line;
            while ((line=reader.ReadLine())!=null) hashes.Add(line.Trim());
        }
        return hashes;
    }

    internal static bool NeedsUpdate(string folder,string latest,HashSet<string> previous) {
        string path=Path.Combine(folder,"acre2_win64.dll");
        if(!File.Exists(path)) return false;
        string current=Hash(File.ReadAllBytes(path));
        return current!=latest && previous.Contains(current);
    }
    internal static string Apply(string folder,byte[] payload,bool remove,HashSet<string> previousHashes) {
        string target=Path.Combine(folder,"acre2_win64.dll"), backup=target+".mexfor-original";
        if(!File.Exists(target)) throw new IOException("Instala ACRE2 2.14.0.1064 para TeamSpeak 3 x64 primero.");
        var current=Hash(File.ReadAllBytes(target));
        var custom=Hash(payload);
        bool previous=previousHashes.Contains(current);
        if(previous && !File.Exists(backup)) throw new IOException("Falta el respaldo de ACRE2 original. No se pudo actualizar.");
        if(current!=Stock && current!=custom && !previous) throw new IOException("La versión de ACRE2 instalada difiere de esta edición. Se conservaron tus archivos.");
        bool saved=File.Exists(backup);
        if(saved && Hash(File.ReadAllBytes(backup))!=Stock) throw new IOException("La copia original requiere revisión.");
        if(remove) {
            if(current==Stock) { if(saved) File.Delete(backup); return "ACRE2 original verificado."; }
            if(!saved) throw new IOException("Falta el respaldo original.");
            File.Replace(backup,target,null);
            if(Hash(File.ReadAllBytes(target))!=Stock) throw new IOException("Error al verificar la restauración.");
            return "Desinstalado. ACRE2 original restaurado y verificado.";
        }
        if(current==custom && saved) return "La variante ya está instalada.";
        if(current==custom) throw new IOException("Falta el respaldo de esta instalación.");
        string temp=Path.Combine(folder,Guid.NewGuid()+".tmp");
        try {
            File.WriteAllBytes(temp,payload);
            if(Hash(File.ReadAllBytes(temp))!=custom) throw new IOException("Escritura incompleta.");
            File.Replace(temp,target,saved?null:backup);
        } finally {if(File.Exists(temp))File.Delete(temp);}
        if(Hash(File.ReadAllBytes(target))!=custom) throw new IOException("No se pudo verificar la DLL instalada.");
        if(previous) return "Megáfono actualizado. Ya puedes abrir TeamSpeak.";
        return "Instalado. Abre TeamSpeak y selecciona el servidor para ver el contador del PA.";
    }
    [STAThread] static void Main() {
        Application.EnableVisualStyles();
        using(var form=new Form()) {
            form.Text="MEXFOR Complementaries · DUPONT Studios"; form.ClientSize=new Size(540,210);
            form.StartPosition=FormStartPosition.CenterScreen;
            var title=new Label{Text="Megáfono de la Silverado",Font=new Font("Segoe UI",15),Left=18,Top=15,Width=500,Height=35};
            var text=new Label{Text="Cierra TeamSpeak 3 antes de instalar o restaurar ACRE2. Conserva este archivo para desinstalar la variante.",Left=20,Top=57,Width=500,Height=43};
            var feedback=new Label{Left=20,Top=151,Width=505,Height=54};
            form.Controls.AddRange(new Control[]{title,text,feedback});
            var install=new Button{Text="Instalar megáfono",Left=20,Top=104,Width=228,Height=35};
            var restore=new Button{Text="Desinstalar y restaurar",Left=260,Top=104,Width=228,Height=35};
            form.Controls.AddRange(new Control[]{install,restore});
            string folder=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),"TS3Client","plugins");
            byte[] payload=null;
            HashSet<string> previous=null;
            using(var timer=new System.Windows.Forms.Timer{Interval=1000}) {
                Action<bool> apply=delegate(bool remove) {
                    try {
                        if(TeamSpeakOpen()) {
                            feedback.Text="Cierra TeamSpeak por completo y vuelve a pulsar el botón.";
                            return;
                        }
                        feedback.Text=Apply(folder,payload,remove,previous);
                        install.Enabled=remove;
                        restore.Enabled=!remove;
                    } catch(Exception ex) { feedback.Text=ex.Message; }
                };
                Action update=delegate {
                    if(TeamSpeakOpen()) {
                        feedback.Text="Versión anterior detectada. Cierra TeamSpeak y se actualizará automáticamente.";
                        timer.Start();
                        return;
                    }
                    timer.Stop();
                    install.Enabled=true;
                    install.Text="Actualizar megáfono";
                    restore.Enabled=true;
                    apply(false);
                };
                install.Click+=delegate {apply(false);};
                restore.Click+=delegate {apply(true);};
                timer.Tick+=delegate {update();};
                form.Shown+=delegate {
                    try {
                        using(var stream=Assembly.GetExecutingAssembly().GetManifestResourceStream("silverado.dll"))
                        using(var buffer=new MemoryStream()) {
                            stream.CopyTo(buffer);
                            payload=buffer.ToArray();
                        }
                        previous=ReadPrevious();
                        string latest=Hash(payload);
                        if(NeedsUpdate(folder,latest,previous)) {
                            install.Enabled=restore.Enabled=false;
                            update();
                        } else {
                            string path=Path.Combine(folder,"acre2_win64.dll");
                            bool current=File.Exists(path) && Hash(File.ReadAllBytes(path))==latest;
                            install.Enabled=!current;
                            restore.Enabled=current;
                            if(current) feedback.Text="El megáfono ya está actualizado.";
                        }
                    } catch(Exception ex) {
                        feedback.Text=ex.Message;
                        install.Enabled=restore.Enabled=false;
                    }
                };
                Application.Run(form);
            }
        }
    }
    static bool TeamSpeakOpen() {
        var processes=Process.GetProcessesByName("ts3client_win64");
        try { return processes.Length>0; }
        finally { foreach(var p in processes) p.Dispose(); }
    }
}
