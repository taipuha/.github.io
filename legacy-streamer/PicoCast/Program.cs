using System;
using System.Diagnostics;
using System.Windows.Forms;

namespace PicoCast
{
    internal static class Program
    {
        [STAThread]
        private static void Main()
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            try
            {
                // The request explicitly calls for ABOVE_NORMAL. This can make the
                // whole PC less responsive; use NORMAL if the desktop stutters.
                Process.GetCurrentProcess().PriorityClass = ProcessPriorityClass.AboveNormal;
            }
            catch (Exception ex)
            {
                // Priority is an optimization, not a reason to prevent startup.
                System.Diagnostics.Trace.WriteLine("Could not set process priority: " + ex.Message);
            }

            try
            {
                using (MainForm form = new MainForm())
                {
                    Application.Run(form);
                }
            }
            catch (Exception ex)
            {
                MessageBox.Show(
                    Localization.T("PicoCast could not start.\n\n") + ex.Message,
                    "PicoCast",
                    MessageBoxButtons.OK,
                    MessageBoxIcon.Error);
            }
        }
    }
}
