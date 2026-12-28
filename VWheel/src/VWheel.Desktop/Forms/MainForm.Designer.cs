namespace VWheel.Desktop.Forms;

public partial class MainForm
{
    private Button btnStart = null!;
    private Button btnClose = null!;
    private TextBox txtLog = null!;
    private Label lblTitle = null!;
    private Label lblAbout = null!;
    private Label lblLangToggle = null!;

    private void InitializeComponent()
    {
        btnStart = new Button();
        btnClose = new Button();
        txtLog = new TextBox();
        lblTitle = new Label();
        lblAbout = new Label();
        lblLangToggle = new Label();
        SuspendLayout();

        // btnStart
        btnStart.BackColor = Color.FromArgb(192, 255, 192);
        btnStart.Cursor = Cursors.Hand;
        btnStart.Location = new Point(620, 92);
        btnStart.Name = "btnStart";
        btnStart.Size = new Size(120, 32);
        btnStart.TabIndex = 0;
        btnStart.Text = "Start";
        btnStart.UseVisualStyleBackColor = false;
        btnStart.Click += BtnStart_Click;

        // btnClose
        btnClose.BackColor = Color.FromArgb(255, 192, 192);
        btnClose.Cursor = Cursors.Hand;
        btnClose.Location = new Point(620, 136);
        btnClose.Name = "btnClose";
        btnClose.Size = new Size(120, 32);
        btnClose.TabIndex = 1;
        btnClose.Text = "Hide";
        btnClose.UseVisualStyleBackColor = false;
        btnClose.Click += BtnClose_Click;

        // txtLog
        txtLog.BackColor = Color.FromArgb(48, 48, 48);
        txtLog.ForeColor = Color.White;
        txtLog.Font = new Font("Consolas", 9.5F);
        txtLog.Location = new Point(31, 92);
        txtLog.Multiline = true;
        txtLog.Name = "txtLog";
        txtLog.ReadOnly = true;
        txtLog.Size = new Size(560, 260);
        txtLog.TabIndex = 2;
        txtLog.TabStop = false;

        // lblTitle
        lblTitle.AutoSize = true;
        lblTitle.BackColor = Color.Transparent;
        lblTitle.Font = new Font("Segoe UI", 28F, FontStyle.Bold);
        lblTitle.ForeColor = Color.FromArgb(0, 192, 192);
        lblTitle.Location = new Point(28, 16);
        lblTitle.Name = "lblTitle";
        lblTitle.Size = new Size(330, 52);
        lblTitle.TabIndex = 3;
        lblTitle.Text = "VWheel Receiver";

        // lblAbout
        lblAbout.AutoSize = true;
        lblAbout.BackColor = Color.Transparent;
        lblAbout.Font = new Font("Segoe UI", 10.5F);
        lblAbout.ForeColor = Color.White;
        lblAbout.Location = new Point(31, 372);
        lblAbout.Name = "lblAbout";
        lblAbout.TabIndex = 4;
        lblAbout.Text = "By Adi";

        // lblLangToggle
        lblLangToggle.AutoSize = true;
        lblLangToggle.Anchor = AnchorStyles.Top | AnchorStyles.Right;
        lblLangToggle.ForeColor = Color.DodgerBlue;
        lblLangToggle.Font = new Font("Segoe UI", 10F, FontStyle.Bold);
        lblLangToggle.Location = new Point(620, 20);
        lblLangToggle.Name = "lblLangToggle";
        lblLangToggle.TabIndex = 5;
        lblLangToggle.Text = "[ Cambiar a Español ]";

        // MainForm
        AutoScaleDimensions = new SizeF(7F, 15F);
        AutoScaleMode = AutoScaleMode.Font;
        BackColor = Color.Black;
        ClientSize = new Size(800, 450);
        Controls.Add(lblLangToggle);
        Controls.Add(lblAbout);
        Controls.Add(btnClose);
        Controls.Add(lblTitle);
        Controls.Add(txtLog);
        Controls.Add(btnStart);
        Name = "MainForm";
        Text = "VWheel Receiver - Server";
        ResumeLayout(false);
        PerformLayout();
    }
}
