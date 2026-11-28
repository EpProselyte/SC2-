using System;
using System.Globalization;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Forms;
using System.Xml;

internal static class EquipmentBankGenerator
{
    private const string Publisher = "5-S2-1-12647083";
    private const string FileName = "EscapeFromTyron.SC2Bank";
    private static readonly string Root = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments), "StarCraft II");

    internal static string PublisherDirectory(string root, string profile)
    {
        string accounts = Path.Combine(root, "Accounts");
        string full = Path.GetFullPath(profile);
        string prefix = accounts + Path.DirectorySeparatorChar;
        if (!full.StartsWith(prefix, StringComparison.OrdinalIgnoreCase) ||
            !Regex.IsMatch(full.Substring(prefix.Length), @"\A[0-9]+\\[0-9]+-S2-[0-9]+-[0-9]+\z") ||
            !Directory.Exists(full))
            throw new ArgumentException("请选择 StarCraft II\\Accounts 下已存在的玩家档案目录。");
        return Path.Combine(full, "Banks", Publisher);
    }

    internal static string WriteNew(string directory, int[] levels)
    {
        if (levels == null || levels.Length != 12 || Array.Exists(levels, n => n < 0))
            throw new ArgumentException("需要 12 个非负整数。");
        Directory.CreateDirectory(directory);
        string target = Path.Combine(directory, FileName);
        if (File.Exists(target))
            throw new IOException("存档已存在。请先退出星际争霸 II，并手动备份此文件后重试。");
        string temp = Path.Combine(directory, Guid.NewGuid().ToString("N") + ".tmp");
        try
        {
            using (var stream = new FileStream(temp, FileMode.CreateNew, FileAccess.Write, FileShare.None))
            using (var writer = XmlWriter.Create(stream, new XmlWriterSettings { Encoding = new UTF8Encoding(false), Indent = true }))
            {
                writer.WriteStartDocument();
                writer.WriteStartElement("Bank");
                writer.WriteAttributeString("version", "1");
                writer.WriteStartElement("Section");
                writer.WriteAttributeString("name", "player");
                for (int i = 0; i < levels.Length; i++)
                {
                    writer.WriteStartElement("Key");
                    writer.WriteAttributeString("name", "item" + (i + 1).ToString(CultureInfo.InvariantCulture));
                    writer.WriteStartElement("Value");
                    writer.WriteAttributeString("int", levels[i].ToString(CultureInfo.InvariantCulture));
                    writer.WriteEndElement();
                    writer.WriteEndElement();
                }
                writer.WriteEndDocument();
            }
            File.Move(temp, target);
            return target;
        }
        finally
        {
            if (File.Exists(temp))
                File.Delete(temp);
        }
    }

    [STAThread]
    private static void Main()
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        using (var window = new Form { Text = "塔伦星球撤离战 · 装备存档生成器", Width = 650,
            AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, StartPosition = FormStartPosition.CenterScreen })
        using (var panel = new FlowLayoutPanel { Dock = DockStyle.Fill, FlowDirection = FlowDirection.TopDown,
            WrapContents = false, Padding = new Padding(12), AutoSize = true })
        {
            var local = new CheckBox { Text = "本地编辑器测试（不写入战网发布者目录）", AutoSize = true };
            var destination = new Label { Text = "请选择战网玩家档案", AutoSize = true, MaximumSize = new System.Drawing.Size(620, 0) };
            var choose = new Button { Text = "选择玩家档案…", AutoSize = true };
            string publisherDirectory = null;
            Action update = () => {
                choose.Enabled = !local.Checked;
                string path = local.Checked ? Path.Combine(Root, "Banks") : publisherDirectory;
                destination.Text = path == null ? "请选择战网玩家档案" : Path.Combine(path, FileName);
            };
            local.CheckedChanged += delegate { update(); };
            choose.Click += delegate {
                using (var browser = new FolderBrowserDialog { Description = "选择 Accounts 下的玩家档案（如 5-S2-1-…），无需打开 Banks", ShowNewFolderButton = false })
                {
                    string accounts = Path.Combine(Root, "Accounts");
                    if (Directory.Exists(accounts))
                        browser.SelectedPath = accounts;
                    if (browser.ShowDialog(window) != DialogResult.OK)
                        return;
                    try { publisherDirectory = PublisherDirectory(Root, browser.SelectedPath); update(); }
                    catch (ArgumentException error) { MessageBox.Show(window, error.Message, "路径无效"); }
                }
            };
            panel.Controls.Add(local);
            panel.Controls.Add(choose);
            panel.Controls.Add(destination);
            var equipment = new NumericUpDown[12];
            for (int slot = 0; slot < 4; slot++)
            {
                var row = new FlowLayoutPanel { AutoSize = true, WrapContents = false };
                row.Controls.Add(new Label { Text = "部位 " + (slot + 1), AutoSize = true });
                for (int i = slot * 3; i < slot * 3 + 3; i++)
                {
                    row.Controls.Add(new Label { Text = "装备 " + (i + 1), AutoSize = true });
                    equipment[i] = new NumericUpDown { Minimum = 0, Maximum = int.MaxValue, Width = 100 };
                    row.Controls.Add(equipment[i]);
                }
                panel.Controls.Add(row);
            }
            var save = new Button { Text = "生成存档（不覆盖）", AutoSize = true };
            save.Click += delegate {
                string directory = local.Checked ? Path.Combine(Root, "Banks") : publisherDirectory;
                if (directory == null)
                {
                    MessageBox.Show(window, "请先选择玩家档案，或勾选本地编辑器测试。", "未选择档案");
                    return;
                }
                try
                {
                    string file = WriteNew(directory, Array.ConvertAll(equipment, entry => Decimal.ToInt32(entry.Value)));
                    MessageBox.Show(window, file, "存档已生成");
                }
                catch (IOException error) { MessageBox.Show(window, error.Message, "未生成存档"); }
                catch (UnauthorizedAccessException error) { MessageBox.Show(window, error.Message, "未生成存档"); }
            };
            panel.Controls.Add(save);
            window.Controls.Add(panel);
            window.AcceptButton = save;
            Application.Run(window);
        }
    }
}
