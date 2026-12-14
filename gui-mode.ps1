# =====================================================================
#  GUI MODE  —  Windows Forms -ikkuna
#  Liitä tämä tiedosto-osio ENNEN kohtaa "STARTUP MODE PICKER"
# =====================================================================

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$script:G = @{}   # GUI-kontrollit (script-scope, jotta event handlerit näkevät ne)

function Get-GuiColor($lang) {
    switch ($lang) {
        "node"   { return [Drawing.Color]::FromArgb(110, 220, 120) }
        "python" { return [Drawing.Color]::FromArgb(240, 210, 80)  }
        "react"  { return [Drawing.Color]::FromArgb(90, 210, 240)  }
        "go"     { return [Drawing.Color]::FromArgb(100, 150, 255) }
        "rust"   { return [Drawing.Color]::FromArgb(255, 110, 90)  }
        "ts"     { return [Drawing.Color]::FromArgb(60, 170, 200)  }
        "bun"    { return [Drawing.Color]::FromArgb(230, 130, 230) }
        default  { return [Drawing.Color]::White }
    }
}

function Get-ProjectMeta($name) {
    $meta = Join-Path (Join-Path $ROOT $name) "meta.json"
    if (Test-Path $meta) { return (Get-Content $meta | ConvertFrom-Json) }
    return $null
}

function Save-ProjectMeta($name, $data) {
    $meta = Join-Path (Join-Path $ROOT $name) "meta.json"
    $data | ConvertTo-Json | Set-Content $meta
}

function Show-GuiMsg($text, $title = "MAKE CLI", $icon = "Information") {
    [Windows.Forms.MessageBox]::Show($script:G.Form, $text, $title, "OK", $icon) | Out-Null
}

function Get-GuiSelected {
    $lv = $script:G.List
    if ($lv.SelectedItems.Count -eq 0) { return $null }
    return $lv.SelectedItems[0].Text
}

# -------------------------
# Yleinen syöttödialogi
# -------------------------
function Read-GuiInput($title, $prompt, $default = "") {
    $f = New-Object Windows.Forms.Form
    $f.Text = $title
    $f.ClientSize = New-Object Drawing.Size(400, 120)
    $f.StartPosition = "CenterParent"
    $f.FormBorderStyle = "FixedDialog"
    $f.MaximizeBox = $false; $f.MinimizeBox = $false

    $l = New-Object Windows.Forms.Label
    $l.Text = $prompt; $l.Location = '15,12'; $l.Size = '370,20'

    $tb = New-Object Windows.Forms.TextBox
    $tb.Text = $default; $tb.Location = '15,38'; $tb.Size = '370,24'

    $ok = New-Object Windows.Forms.Button
    $ok.Text = "OK"; $ok.Location = '225,78'; $ok.DialogResult = "OK"
    $cancel = New-Object Windows.Forms.Button
    $cancel.Text = "Cancel"; $cancel.Location = '310,78'; $cancel.DialogResult = "Cancel"

    $f.AcceptButton = $ok; $f.CancelButton = $cancel
    $f.Controls.AddRange(@($l, $tb, $ok, $cancel))

    $result = $f.ShowDialog($script:G.Form)
    $text = $tb.Text
    $f.Dispose()
    if ($result -eq "OK") { return $text }
    return $null
}

# -------------------------
# Uusi projekti -dialogi
# -------------------------
function Show-GuiNewProject {
    $f = New-Object Windows.Forms.Form
    $f.Text = "New project"
    $f.ClientSize = New-Object Drawing.Size(360, 160)
    $f.StartPosition = "CenterParent"
    $f.FormBorderStyle = "FixedDialog"
    $f.MaximizeBox = $false; $f.MinimizeBox = $false

    $l1 = New-Object Windows.Forms.Label
    $l1.Text = "Language"; $l1.Location = '15,15'; $l1.Size = '100,20'
    $cb = New-Object Windows.Forms.ComboBox
    $cb.DropDownStyle = "DropDownList"; $cb.Location = '120,12'; $cb.Size = '220,24'
    @("node","python","react","go","rust","ts","bun") | ForEach-Object { $cb.Items.Add($_) | Out-Null }
    $cb.SelectedIndex = 0

    $l2 = New-Object Windows.Forms.Label
    $l2.Text = "Project name"; $l2.Location = '15,55'; $l2.Size = '100,20'
    $tb = New-Object Windows.Forms.TextBox
    $tb.Location = '120,52'; $tb.Size = '220,24'

    $ok = New-Object Windows.Forms.Button
    $ok.Text = "Create"; $ok.Location = '185,115'; $ok.DialogResult = "OK"
    $cancel = New-Object Windows.Forms.Button
    $cancel.Text = "Cancel"; $cancel.Location = '265,115'; $cancel.DialogResult = "Cancel"
    $f.AcceptButton = $ok; $f.CancelButton = $cancel
    $f.Controls.AddRange(@($l1, $cb, $l2, $tb, $ok, $cancel))

    $result = $f.ShowDialog($script:G.Form)
    $lang = [string]$cb.SelectedItem
    $name = $tb.Text.Trim()
    $f.Dispose()
    if ($result -ne "OK") { return $null }

    if (!$name) { Show-GuiMsg "Project name is required." "New project" "Warning"; return $null }
    if ($name.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) {
        Show-GuiMsg "Name contains invalid characters." "New project" "Warning"; return $null
    }
    if (Test-Path (Join-Path $ROOT $name)) {
        Show-GuiMsg "Project '$name' already exists." "New project" "Warning"; return $null
    }

    New-Template $lang $name 6>&1 | Out-Null
    return $name
}

# -------------------------
# Esikatselupaneeli
# -------------------------
function Update-GuiPreview {
    $rtb = $script:G.Preview
    $name = Get-GuiSelected
    $rtb.Clear()
    if (!$name) { $rtb.Text = "Select a project from the list."; return }

    $target = Join-Path $ROOT $name
    if (!(Test-Path $target)) { return }

    $d = Get-ProjectMeta $name
    $lang = "?"; $created = ""; $tags = @(); $note = ""
    if ($d) {
        $lang = $d.lang; $created = $d.created
        if ($d.PSObject.Properties["tags"]) { $tags = @($d.tags) }
        if ($d.PSObject.Properties["note"]) { $note = $d.note }
    }

    $files  = @(Get-ChildItem $target -Recurse -File)
    $size   = ($files | Measure-Object -Property Length -Sum).Sum
    $sizeKB = [math]::Round(($size / 1KB), 2)

    $rtb.SelectionFont  = New-Object Drawing.Font("Segoe UI", 14, [Drawing.FontStyle]::Bold)
    $rtb.SelectionColor = Get-GuiColor $lang
    $rtb.AppendText("$name`r`n")

    $rtb.SelectionFont  = New-Object Drawing.Font("Segoe UI", 9)
    $rtb.SelectionColor = [Drawing.Color]::Gainsboro
    $rtb.AppendText("Language:  $lang`r`n")
    $rtb.AppendText("Created:   $created`r`n")
    $rtb.AppendText("Files:     $($files.Count)   ($sizeKB KB)`r`n")
    if ($tags.Count -gt 0) { $rtb.AppendText("Tags:      $(($tags | ForEach-Object { "#$_" }) -join '  ')`r`n") }
    if ($note)             { $rtb.AppendText("Note:      $note`r`n") }
    $rtb.AppendText("`r`nPath:`r`n$target`r`n`r`nFiles:`r`n")

    $rtb.SelectionColor = [Drawing.Color]::Gray
    foreach ($f in $files) {
        $rel = $f.FullName.Replace($target, "").TrimStart("\", "/")
        $rtb.AppendText("  • $rel`r`n")
    }
    $rtb.SelectionStart = 0
}

# -------------------------
# Projektilistan päivitys
# -------------------------
function Update-GuiList($keepName = $null) {
    $lv = $script:G.List
    $filter = $script:G.Search.Text.Trim()
    if (!$keepName) { $keepName = Get-GuiSelected }

    $lv.BeginUpdate()
    $lv.Items.Clear()

    foreach ($p in @(Get-ChildItem $ROOT -Directory)) {
        $d = Get-ProjectMeta $p.Name
        $lang = "?"; $created = ""; $tags = @()
        if ($d) {
            $lang = $d.lang; $created = $d.created
            if ($d.PSObject.Properties["tags"]) { $tags = @($d.tags) }
        }
        $tagStr = ($tags | ForEach-Object { "#$_" }) -join " "

        if ($filter) {
            $hit = ($p.Name -like "*$filter*") -or ($lang -like "*$filter*") -or ($tags | Where-Object { $_ -like "*$filter*" })
            if (!$hit) { continue }
        }

        $item = New-Object Windows.Forms.ListViewItem($p.Name)
        $item.SubItems.Add($lang)    | Out-Null
        $item.SubItems.Add($created) | Out-Null
        $item.SubItems.Add($tagStr)  | Out-Null
        $item.ForeColor = Get-GuiColor $lang
        $lv.Items.Add($item) | Out-Null
        if ($p.Name -eq $keepName) { $item.Selected = $true }
    }

    $lv.EndUpdate()
    $script:G.Status.Text = "  $($lv.Items.Count) project(s)   •   $ROOT"
    Update-GuiPreview
}

# -------------------------
# Toiminnot
# -------------------------
function Invoke-GuiAction($action) {
    if ($action -eq "new") {
        $n = Show-GuiNewProject
        if ($n) { Update-GuiList $n }
        return
    }

    $name = Get-GuiSelected
    if (!$name) { Show-GuiMsg "Select a project first." "MAKE CLI" "Information"; return }
    $target = Join-Path $ROOT $name
    $psExe  = (Get-Process -Id $PID).Path

    try {
        switch ($action) {
            "run" {
                $d = Get-ProjectMeta $name
                if (!$d) { Show-GuiMsg "No meta.json - can't detect language." "Run" "Warning"; return }
                $cmd = switch ($d.lang) {
                    "node"   { "node index.js" }
                    "python" { "python main.py" }
                    "react"  { "npm install; npm run dev" }
                    "go"     { "go run main.go" }
                    "rust"   { "rustc main.rs -o main_out; if (`$LASTEXITCODE -eq 0) { ./main_out }" }
                    "ts"     { "npx ts-node index.ts" }
                    "bun"    { "bun run index.ts" }
                    default  { $null }
                }
                if (!$cmd) { Show-GuiMsg "Don't know how to run '$($d.lang)'." "Run" "Warning"; return }
                Start-Process $psExe -ArgumentList "-NoExit", "-Command", "`"Set-Location -LiteralPath '$target'; $cmd`""
                Write-History "RUN" "$name"
            }
            "edit"   { Edit-Project $name 6>&1 | Out-Null }
            "folder" { Start-Process explorer.exe "`"$target`"" }
            "deps" {
                $d = Get-ProjectMeta $name
                $cmd = switch ($d.lang) {
                    { $_ -in "node","react","ts","bun" } {
                        if (Get-Command bun -ErrorAction SilentlyContinue) { "bun install" } else { "npm install" }
                    }
                    "python" { "pip install -r requirements.txt" }
                    "go"     { "go mod tidy" }
                    "rust"   { "cargo build" }
                    default  { $null }
                }
                if (!$cmd) { Show-GuiMsg "No dependency install defined for '$($d.lang)'." "Deps" "Warning"; return }
                Start-Process $psExe -ArgumentList "-NoExit", "-Command", "`"Set-Location -LiteralPath '$target'; $cmd`""
            }
            "git" {
                if (!(Get-Command git -ErrorAction SilentlyContinue)) { Show-GuiMsg "git not found in PATH." "Git" "Error"; return }
                Init-Git $name 6>&1 | Out-Null
                Show-GuiMsg "Git repo initialized in '$name'." "Git"
            }
            "export" {
                Export-Project $name 6>&1 | Out-Null
                $zip = Join-Path $PWD "$name.zip"
                if (Test-Path $zip) { Start-Process explorer.exe "/select,`"$zip`"" }
                else { Show-GuiMsg "Export failed." "Export" "Error" }
            }
            "clone" {
                $new = Read-GuiInput "Clone" "New name for the copy of '$name':" "$name-copy"
                if ($new) {
                    if (Test-Path (Join-Path $ROOT $new)) { Show-GuiMsg "Project '$new' already exists." "Clone" "Warning"; return }
                    Clone-Project $name $new 6>&1 | Out-Null
                    Update-GuiList $new
                }
            }
            "note" {
                $d = Get-ProjectMeta $name
                if (!$d) { return }
                $cur = ""
                if ($d.PSObject.Properties["note"]) { $cur = $d.note }
                $new = Read-GuiInput "Note" "Note for '$name' (empty clears):" $cur
                if ($null -ne $new) {
                    if (!$d.PSObject.Properties["note"]) { $d | Add-Member -NotePropertyName "note" -NotePropertyValue "" }
                    $d.note = $new
                    Save-ProjectMeta $name $d
                    if ($new) { Write-History "NOTE" "$name  ← $new" } else { Write-History "NOTE_CLEARED" "$name" }
                    Update-GuiPreview
                }
            }
            "tag" {
                $d = Get-ProjectMeta $name
                if (!$d) { return }
                $cur = @()
                if ($d.PSObject.Properties["tags"]) { $cur = @($d.tags) }
                $new = Read-GuiInput "Tags" "Tags for '$name' (comma separated):" ($cur -join ", ")
                if ($null -ne $new) {
                    $newTags = @($new -split "," | ForEach-Object { $_.Trim().TrimStart("#") } | Where-Object { $_ })
                    if (!$d.PSObject.Properties["tags"]) { $d | Add-Member -NotePropertyName "tags" -NotePropertyValue @() }
                    $d.tags = $newTags
                    Save-ProjectMeta $name $d
                    Write-History "TAGS_SET" "$name  $(($newTags | ForEach-Object { "#$_" }) -join ' ')"
                    Update-GuiList $name
                }
            }
            "rename" {
                $new = Read-GuiInput "Rename" "New name for '$name':" $name
                if ($new -and $new -ne $name) {
                    if (Test-Path (Join-Path $ROOT $new)) { Show-GuiMsg "Project '$new' already exists." "Rename" "Warning"; return }
                    Rename-Project $name $new 6>&1 | Out-Null
                    Update-GuiList $new
                }
            }
            "delete" {
                $answer = [Windows.Forms.MessageBox]::Show($script:G.Form, "Delete project '$name'?`nThis cannot be undone.", "Delete", "YesNo", "Warning")
                if ($answer -eq "Yes") {
                    Remove-Item $target -Recurse -Force
                    Write-History "DELETED" "$name"
                    Update-GuiList $null
                }
            }
        }
    } catch {
        Show-GuiMsg "$_" "Error" "Error"
    }
}

# -------------------------
# Pääikkuna
# -------------------------
function Show-GUI {
    Ensure-Root
    [Windows.Forms.Application]::EnableVisualStyles()

    $cBg    = [Drawing.Color]::FromArgb(24, 26, 31)
    $cPanel = [Drawing.Color]::FromArgb(32, 35, 42)
    $cText  = [Drawing.Color]::Gainsboro
    $cAcc   = [Drawing.Color]::FromArgb(0, 170, 200)

    $form = New-Object Windows.Forms.Form
    $form.Text = "MAKE MULTI CLI - GUI Mode"
    $form.Size = New-Object Drawing.Size(1020, 640)
    $form.MinimumSize = New-Object Drawing.Size(860, 520)
    $form.StartPosition = "CenterScreen"
    $form.BackColor = $cBg
    $form.ForeColor = $cText
    $form.Font = New-Object Drawing.Font("Segoe UI", 9.5)
    $script:G.Form = $form

    # Lista (Fill) — lisätään ensin
    $lv = New-Object Windows.Forms.ListView
    $lv.Dock = "Fill"; $lv.View = "Details"; $lv.FullRowSelect = $true
    $lv.MultiSelect = $false; $lv.HideSelection = $false; $lv.GridLines = $false
    $lv.BackColor = $cPanel; $lv.ForeColor = $cText; $lv.BorderStyle = "None"
    $lv.Font = New-Object Drawing.Font("Segoe UI", 10.5)
    $lv.Columns.Add("Name", 190)    | Out-Null
    $lv.Columns.Add("Lang", 80)     | Out-Null
    $lv.Columns.Add("Created", 150) | Out-Null
    $lv.Columns.Add("Tags", 160)    | Out-Null
    $lv.Add_SelectedIndexChanged({ Update-GuiPreview })
    $lv.Add_DoubleClick({ Invoke-GuiAction "edit" })
    $script:G.List = $lv

    # Oikea paneeli
    $right = New-Object Windows.Forms.Panel
    $right.Dock = "Right"; $right.Width = 380; $right.BackColor = $cBg
    $right.Padding = New-Object Windows.Forms.Padding(8)

    $rtb = New-Object Windows.Forms.RichTextBox
    $rtb.Dock = "Fill"; $rtb.ReadOnly = $true; $rtb.BorderStyle = "None"
    $rtb.BackColor = $cPanel; $rtb.ForeColor = $cText
    $script:G.Preview = $rtb

    $flow = New-Object Windows.Forms.FlowLayoutPanel
    $flow.Dock = "Bottom"; $flow.Height = 170; $flow.BackColor = $cBg
    $flow.Padding = New-Object Windows.Forms.Padding(0, 8, 0, 0)

    $buttons = @(
        @{ t = "▶ Run";        c = "run"    }
        @{ t = "✏ Edit";       c = "edit"   }
        @{ t = "📂 Folder";    c = "folder" }
        @{ t = "📦 Deps";      c = "deps"   }
        @{ t = "🔧 Git init";  c = "git"    }
        @{ t = "📤 Export";    c = "export" }
        @{ t = "📋 Clone";     c = "clone"  }
        @{ t = "📝 Note";      c = "note"   }
        @{ t = "🏷 Tags";      c = "tag"    }
        @{ t = "✏ Rename";    c = "rename" }
        @{ t = "🗑 Delete";    c = "delete" }
    )
    foreach ($b in $buttons) {
        $btn = New-Object Windows.Forms.Button
        $btn.Text = $b.t; $btn.Tag = $b.c
        $btn.Size = New-Object Drawing.Size(113, 34)
        $btn.FlatStyle = "Flat"; $btn.FlatAppearance.BorderColor = [Drawing.Color]::FromArgb(70, 75, 85)
        $btn.BackColor = $cPanel; $btn.ForeColor = $cText
        $btn.Add_Click({ Invoke-GuiAction $this.Tag })
        $flow.Controls.Add($btn)
    }

    $right.Controls.Add($rtb)
    $right.Controls.Add($flow)

    # Yläpalkki
    $top = New-Object Windows.Forms.Panel
    $top.Dock = "Top"; $top.Height = 52; $top.BackColor = $cBg
    $top.Padding = New-Object Windows.Forms.Padding(8)

    $newBtn = New-Object Windows.Forms.Button
    $newBtn.Text = "＋ New project"; $newBtn.Tag = "new"
    $newBtn.Location = '10,9'; $newBtn.Size = New-Object Drawing.Size(140, 34)
    $newBtn.FlatStyle = "Flat"; $newBtn.FlatAppearance.BorderSize = 0
    $newBtn.BackColor = $cAcc; $newBtn.ForeColor = [Drawing.Color]::Black
    $newBtn.Font = New-Object Drawing.Font("Segoe UI", 9.5, [Drawing.FontStyle]::Bold)
    $newBtn.Add_Click({ Invoke-GuiAction "new" })

    $lbl = New-Object Windows.Forms.Label
    $lbl.Text = "🔍"; $lbl.Location = '170,15'; $lbl.AutoSize = $true

    $search = New-Object Windows.Forms.TextBox
    $search.Location = '200,13'; $search.Width = 260
    $search.BackColor = $cPanel; $search.ForeColor = $cText; $search.BorderStyle = "FixedSingle"
    $search.Add_TextChanged({ Update-GuiList })
    $script:G.Search = $search

    $top.Controls.AddRange(@($newBtn, $lbl, $search))

    # Tilarivi
    $status = New-Object Windows.Forms.Label
    $status.Dock = "Bottom"; $status.Height = 24; $status.ForeColor = [Drawing.Color]::Gray
    $status.TextAlign = "MiddleLeft"
    $script:G.Status = $status

    # Järjestys: Fill ensin, reunat sen jälkeen
    $form.Controls.Add($lv)
    $form.Controls.Add($right)
    $form.Controls.Add($top)
    $form.Controls.Add($status)

    Update-GuiList
    Write-History "GUI_OPENED"
    $form.ShowDialog() | Out-Null
    $form.Dispose()
}
