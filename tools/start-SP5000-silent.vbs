' SP5000 WinUSB translator - silent launcher (no console window)
' 放到和 run_sp5000.py 同一个目录，双击即可。
' 找不到 pythonw 时会弹框提示，请改用 start-SP5000.bat 排查。
Option Explicit

Dim sh, fso, here, script, logf, cand, py, i, cmd, rc
Set sh  = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")

here   = fso.GetParentFolderName(WScript.ScriptFullName)
script = here & "\run_sp5000.py"
logf   = here & "\sp5000_usb.log"

If Not fso.FileExists(script) Then
  MsgBox "找不到转译层脚本:" & vbCrLf & script & vbCrLf & vbCrLf & _
         "请把本文件与 run_sp5000.py 放在同一目录。", 16, "SP5000"
  WScript.Quit 1
End If

cand = Array( _
  sh.ExpandEnvironmentStrings("%LOCALAPPDATA%") & "\Programs\Python\Python313\pythonw.exe", _
  sh.ExpandEnvironmentStrings("%LOCALAPPDATA%") & "\Programs\Python\Python312\pythonw.exe", _
  sh.ExpandEnvironmentStrings("%LOCALAPPDATA%") & "\Programs\Python\Python311\pythonw.exe", _
  "C:\Python313\pythonw.exe", _
  "C:\Python312\pythonw.exe", _
  "C:\Python311\pythonw.exe", _
  "C:\Python310\pythonw.exe")

py = ""
For i = 0 To UBound(cand)
  If py = "" Then
    If fso.FileExists(cand(i)) Then py = cand(i)
  End If
Next

If py = "" Then
  MsgBox "找不到 pythonw.exe。" & vbCrLf & _
         "请安装 Python 3.9+ 后执行 pip install frida pyusb libusb-package，" & vbCrLf & _
         "或用同目录下的 start-SP5000.bat 查看详细报错。", 16, "SP5000"
  WScript.Quit 2
End If

sh.CurrentDirectory = here
cmd = """" & py & """ """ & script & """ --mode auto --log """ & logf & """"
rc = sh.Run(cmd, 0, False)
If rc <> 0 Then
  MsgBox "启动转译层失败 (code " & rc & ")。" & vbCrLf & _
         "请改用同目录下的 start-SP5000.bat 查看报错。", 16, "SP5000"
End If
