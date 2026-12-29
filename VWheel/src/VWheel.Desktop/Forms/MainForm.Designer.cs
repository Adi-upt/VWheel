namespace VWheel.Desktop.Forms;

public partial class MainForm
{
    private Button btnStart = null!;
    private Button btnClose = null!;
    private TextBox txtLog = null!;
    private Label lblTitle = null!;
    private Label lblAbout = null!;
    private Label lblLangToggle = null!;
    private GroupBox grpCalibration = null!;
    private Label lblRotation = null!;
    private ComboBox cmbRotation = null!;
    private Label lblDeadzone = null!;
    private NumericUpDown numDeadzone = null!;
    private Label lblGamma = null!;
    private NumericUpDown numGamma = null!;
    private Label lblCurveHint = null!;

    private void InitializeComponent()
    {
        btnStart = new Button();
        btnClose = new Button();
        txtLog = new TextBox();
        lblTitle = new Label();
        lblAbout = new Label();
        lblLangToggle = new Label();
        grpCalibration = new GroupBox();
        lblRotation = new Label();
        cmbRotation = new ComboBox();
        lblDeadzone = new Label();
        numDeadzone = new NumericUpDown();
        lblGamma = new Label();
        numGamma = new NumericUpDown();
        lblCurveHint = new Label();
        grpCalibration.SuspendLayout();
        ((System.ComponentModel.ISupportInitialize)numDeadzone).BeginInit();
        ((System.ComponentModel.ISupportInitialize)numGamma).BeginInit();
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

        // grpCalibration
        grpCalibration.BackColor = Color.FromArgb(24, 24, 24);
        grpCalibration.ForeColor = Color.FromArgb(0, 210, 210);
        grpCalibration.Font = new Font("Segoe UI", 8.5F, FontStyle.Bold);
        grpCalibration.Location = new Point(608, 184);
        grpCalibration.Name = "grpCalibration";
        grpCalibration.Size = new Size(176, 196);
        grpCalibration.TabIndex = 6;
        grpCalibration.TabStop = false;
        grpCalibration.Text = "Steering Calibration";
        grpCalibration.Controls.Add(lblRotation);
        grpCalibration.Controls.Add(cmbRotation);
        grpCalibration.Controls.Add(lblDeadzone);
        grpCalibration.Controls.Add(numDeadzone);
        grpCalibration.Controls.Add(lblGamma);
        grpCalibration.Controls.Add(numGamma);
        grpCalibration.Controls.Add(lblCurveHint);

        // lblRotation
        lblRotation.AutoSize = true;
        lblRotation.Font = new Font("Segoe UI", 8.5F);
        lblRotation.ForeColor = Color.White;
        lblRotation.Location = new Point(12, 26);
        lblRotation.Name = "lblRotation";
        lblRotation.Text = "Lock (°):";

        // cmbRotation
        cmbRotation.BackColor = Color.FromArgb(48, 48, 48);
        cmbRotation.DropDownStyle = ComboBoxStyle.DropDownList;
        cmbRotation.Font = new Font("Segoe UI", 8.5F);
        cmbRotation.ForeColor = Color.White;
        cmbRotation.FormattingEnabled = true;
        cmbRotation.Items.AddRange(["180", "270", "360", "540", "720", "900", "1080"]);
        cmbRotation.Location = new Point(12, 46);
        cmbRotation.Name = "cmbRotation";
        cmbRotation.Size = new Size(150, 23);
        cmbRotation.SelectedIndexChanged += CalibrationControl_Changed;

        // lblDeadzone
        lblDeadzone.AutoSize = true;
        lblDeadzone.Font = new Font("Segoe UI", 8.5F);
        lblDeadzone.ForeColor = Color.White;
        lblDeadzone.Location = new Point(12, 78);
        lblDeadzone.Name = "lblDeadzone";
        lblDeadzone.Text = "Deadzone (°):";

        // numDeadzone
        numDeadzone.BackColor = Color.FromArgb(48, 48, 48);
        numDeadzone.DecimalPlaces = 1;
        numDeadzone.Font = new Font("Segoe UI", 8.5F);
        numDeadzone.ForeColor = Color.White;
        numDeadzone.Increment = new decimal([5, 0, 0, 65536]);
        numDeadzone.Location = new Point(12, 98);
        numDeadzone.Maximum = new decimal([15, 0, 0, 0]);
        numDeadzone.Name = "numDeadzone";
        numDeadzone.Size = new Size(150, 23);
        numDeadzone.ValueChanged += CalibrationControl_Changed;

        // lblGamma
        lblGamma.AutoSize = true;
        lblGamma.Font = new Font("Segoe UI", 8.5F);
        lblGamma.ForeColor = Color.White;
        lblGamma.Location = new Point(12, 128);
        lblGamma.Name = "lblGamma";
        lblGamma.Text = "Gamma:";

        // numGamma
        numGamma.BackColor = Color.FromArgb(48, 48, 48);
        numGamma.DecimalPlaces = 2;
        numGamma.Font = new Font("Segoe UI", 8.5F);
        numGamma.ForeColor = Color.White;
        numGamma.Increment = new decimal([5, 0, 0, 131072]);
        numGamma.Location = new Point(12, 148);
        numGamma.Maximum = new decimal([250, 0, 0, 131072]);
        numGamma.Minimum = new decimal([50, 0, 0, 131072]);
        numGamma.Name = "numGamma";
        numGamma.Size = new Size(150, 23);
        numGamma.Value = new decimal([100, 0, 0, 131072]);
        numGamma.ValueChanged += CalibrationControl_Changed;

        // lblCurveHint
        lblCurveHint.AutoSize = true;
        lblCurveHint.Font = new Font("Segoe UI", 7.5F, FontStyle.Italic);
        lblCurveHint.ForeColor = Color.Silver;
        lblCurveHint.Location = new Point(12, 174);
        lblCurveHint.Name = "lblCurveHint";
        lblCurveHint.Text = "1.0 = Linear";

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
        Controls.Add(grpCalibration);
        Controls.Add(lblLangToggle);
        Controls.Add(lblAbout);
        Controls.Add(btnClose);
        Controls.Add(lblTitle);
        Controls.Add(txtLog);
        Controls.Add(btnStart);
        Name = "MainForm";
        Text = "VWheel Receiver - Server";
        grpCalibration.ResumeLayout(false);
        grpCalibration.PerformLayout();
        ((System.ComponentModel.ISupportInitialize)numDeadzone).EndInit();
        ((System.ComponentModel.ISupportInitialize)numGamma).EndInit();
        ResumeLayout(false);
        PerformLayout();
    }
}
