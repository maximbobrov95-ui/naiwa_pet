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
  /resource:assets\look_front.png,look_front.png ^
  /resource:assets\look_listen.png,look_listen.png ^
  /resource:assets\point.png,point.png ^
  /resource:assets\peace.png,peace.png ^
  /resource:assets\look1.png,look1.png ^
  /resource:assets\look2.png,look2.png ^
  /resource:assets\look3.png,look3.png ^
  /resource:assets\run1.png,run1.png ^
  /resource:assets\run2.png,run2.png ^
  /resource:assets\run3.png,run3.png ^
  /resource:assets\run4.png,run4.png ^
  /resource:assets\run5.png,run5.png ^
  /resource:assets\run6.png,run6.png ^
  /resource:assets\wave1.png,wave1.png ^
  /resource:assets\wave2.png,wave2.png ^
  /resource:assets\wave3.png,wave3.png ^
  /resource:assets\wave4.png,wave4.png ^
  /resource:assets\clap1.png,clap1.png ^
  /resource:assets\clap2.png,clap2.png ^
  /resource:assets\clap3.png,clap3.png ^
  /resource:assets\clap4.png,clap4.png ^
  /resource:assets\think1.png,think1.png ^
  /resource:assets\think2.png,think2.png ^
  /resource:assets\think3.png,think3.png ^
  /resource:assets\think4.png,think4.png ^
  /resource:assets\dance1.png,dance1.png ^
  /resource:assets\dance2.png,dance2.png ^
  /resource:assets\dance3.png,dance3.png ^
  /resource:assets\dance4.png,dance4.png ^
  /resource:assets\dance5.png,dance5.png ^
  /resource:assets\dance6.png,dance6.png ^
  /resource:assets\naishu_idle.png,naishu_idle.png ^
  /resource:assets\naishu_blink.png,naishu_blink.png ^
  /resource:assets\naishu_front.png,naishu_front.png ^
  /resource:assets\naishu_look.png,naishu_look.png ^
  /resource:assets\naishu_sad.png,naishu_sad.png ^
  /resource:assets\naishu_rest.png,naishu_rest.png ^
  /resource:assets\naishu_point.png,naishu_point.png ^
  /resource:assets\naishu_run1.png,naishu_run1.png ^
  /resource:assets\naishu_run2.png,naishu_run2.png ^
  /resource:assets\naishu_run3.png,naishu_run3.png ^
  /resource:assets\naishu_run4.png,naishu_run4.png ^
  /resource:assets\naishu_run5.png,naishu_run5.png ^
  /resource:assets\naishu_run6.png,naishu_run6.png ^
  /resource:assets\naishu_wave1.png,naishu_wave1.png ^
  /resource:assets\naishu_wave2.png,naishu_wave2.png ^
  /resource:assets\naishu_wave3.png,naishu_wave3.png ^
  /resource:assets\naishu_wave4.png,naishu_wave4.png ^
  /resource:assets\naishu_jump1.png,naishu_jump1.png ^
  /resource:assets\naishu_jump2.png,naishu_jump2.png ^
  /resource:assets\naishu_jump3.png,naishu_jump3.png ^
  /resource:assets\naishu_jump4.png,naishu_jump4.png ^
  /resource:assets\baji.wav,baji.wav ^
  /resource:assets\gulp.wav,gulp.wav ^
  /resource:assets\laugh.wav,laugh.wav ^
  /resource:assets\cry.wav,cry.wav ^
  /resource:assets\step.wav,step.wav ^
  /resource:assets\slurp.wav,slurp.wav ^
  /resource:assets\burp.wav,burp.wav ^
  /resource:assets\naishu_voice.wav,naishu_voice.wav ^
  /resource:assets\naishu_laugh.wav,naishu_laugh.wav ^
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
