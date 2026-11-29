@echo off
chcp 65001 >nul
setlocal
pushd "%~dp0"

set CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe
if not exist "%CSC%" set CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe
if not exist "%CSC%" (
  echo 找不到 .NET Framework 4 的 csc.exe，请先安装 .NET Framework 4.x
  popd
  exit /b 1
)

if not exist dist mkdir dist

"%CSC%" /nologo /langversion:5 /utf8output /target:winexe /out:"dist\奶娃文件删除器.exe" /win32icon:assets\naiwa.ico ^
  /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.Core.dll ^
  /resource:assets\idle.png,idle.png ^
  /resource:assets\idle_no_pupil.png,idle_no_pupil.png ^
  /resource:assets\eye_pupil.png,eye_pupil.png ^
  /resource:assets\blink.png,blink.png ^
  /resource:assets\chew.png,chew.png ^
  /resource:assets\mouth.png,mouth.png ^
  /resource:assets\hold.png,hold.png ^
  /resource:assets\sad.png,sad.png ^
  /resource:assets\rest.png,rest.png ^
  /resource:assets\peek.png,peek.png ^
  /resource:assets\laugh1.png,laugh1.png ^
  /resource:assets\laugh2.png,laugh2.png ^
  /resource:assets\laugh3.png,laugh3.png ^
  /resource:assets\laugh4.png,laugh4.png ^
  /resource:assets\laugh5.png,laugh5.png ^
  /resource:assets\laugh6.png,laugh6.png ^
  /resource:assets\walk1.png,walk1.png ^
  /resource:assets\walk2.png,walk2.png ^
  /resource:assets\walk3.png,walk3.png ^
  /resource:assets\walk4.png,walk4.png ^
  /resource:assets\walk5.png,walk5.png ^
  /resource:assets\walk6.png,walk6.png ^
  /resource:assets\walk7.png,walk7.png ^
  /resource:assets\walk8.png,walk8.png ^
  /resource:assets\baji.wav,baji.wav ^
  /resource:assets\gulp.wav,gulp.wav ^
  /resource:assets\laugh.wav,laugh.wav ^
  src\naiwa_pet.cs

if errorlevel 1 (
  echo 编译失败
  popd
  exit /b 1
)

powershell -NoProfile -Command "Compress-Archive -Path 'dist\奶娃文件删除器.exe' -DestinationPath 'dist\naiwa-file-deleter-windows.zip' -Force"
if errorlevel 1 (
  echo 压缩失败
  popd
  exit /b 1
)

echo 编译成功:
echo   Exe: dist\奶娃文件删除器.exe
echo   Zip: dist\naiwa-file-deleter-windows.zip
popd
