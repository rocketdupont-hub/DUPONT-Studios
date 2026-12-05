using System;
using System.IO;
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
    internal static string Apply(string folder,byte[] payload,bool remove) {
        string target=Path.Combine(folder,"acre2_win64.dll"), backup=target+".mexfor-original";
        if(!File.Exists(target)) throw new IOException("Instala ACRE2 2.14.0.1064 para TeamSpeak 3 x64 primero.");
        var current=Hash(File.ReadAllBytes(target));
        var custom=Hash(payload);
        bool previous=current=="09F4792514750F21B713812FA3B20157AC5FEDF12DF1A412EB86B354A9D9155F" && File.Exists(backup);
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
            for(int i=0;i<2;i++) {
                bool remove=i==1;
                var button=new Button{Text=remove?"Desinstalar y restaurar":"Instalar megáfono",Left=20+240*i,Top=104,Width=228,Height=35};
                button.Click+=delegate {
                    try {
                        if(Process.GetProcessesByName("ts3client_win64").Length>0) throw new IOException("Cierra TeamSpeak completamente y vuelve a pulsar el botón.");
                        using(var stream=Assembly.GetExecutingAssembly().GetManifestResourceStream("silverado.dll"))
                        using(var buffer=new MemoryStream()) {
                            if(stream==null) throw new IOException("Falta la DLL del megáfono en este paquete.");
                            stream.CopyTo(buffer);
                            feedback.Text=Apply(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),"TS3Client","plugins"),buffer.ToArray(),remove);
                        }
                    } catch(Exception ex) { feedback.Text=ex.Message; }
                };
                form.Controls.Add(button);
            }
            Application.Run(form);
        }
    }
}
