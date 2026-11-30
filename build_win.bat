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
  /resource:assets\naishu_hello.png,naishu_hello.png ^
  /resource:assets\naishu_act1.png,naishu_act1.png ^
  /resource:assets\naishu_act2.png,naishu_act2.png ^
  /resource:assets\naishu_act3.png,naishu_act3.png ^
  /resource:assets\naishu_act4.png,naishu_act4.png ^
  /resource:assets\naishu_act5.png,naishu_act5.png ^
  /resource:assets\naishu_act6.png,naishu_act6.png ^
  /resource:assets\naigou_idle.png,naigou_idle.png ^
  /resource:assets\naigou_act1.png,naigou_act1.png ^
  /resource:assets\naigou_act2.png,naigou_act2.png ^
  /resource:assets\naigou_act3.png,naigou_act3.png ^
  /resource:assets\naigou_act4.png,naigou_act4.png ^
  /resource:assets\naigou_act5.png,naigou_act5.png ^
  /resource:assets\naigou_act6.png,naigou_act6.png ^
  /resource:assets\naidan_idle.png,naidan_idle.png ^
  /resource:assets\naidan_act1.png,naidan_act1.png ^
  /resource:assets\naidan_act2.png,naidan_act2.png ^
  /resource:assets\naidan_act3.png,naidan_act3.png ^
  /resource:assets\naidan_act4.png,naidan_act4.png ^
  /resource:assets\naidan_act5.png,naidan_act5.png ^
  /resource:assets\naidan_act6.png,naidan_act6.png ^
  /resource:assets\naiji_idle.png,naiji_idle.png ^
  /resource:assets\naiji_act1.png,naiji_act1.png ^
  /resource:assets\naiji_act2.png,naiji_act2.png ^
  /resource:assets\naiji_act3.png,naiji_act3.png ^
  /resource:assets\naiji_act4.png,naiji_act4.png ^
  /resource:assets\naiji_act5.png,naiji_act5.png ^
  /resource:assets\naiji_act6.png,naiji_act6.png ^
  /resource:assets\baji.wav,baji.wav ^
  /resource:assets\gulp.wav,gulp.wav ^
  /resource:assets\laugh.wav,laugh.wav ^
  /resource:assets\cry.wav,cry.wav ^
  /resource:assets\step.wav,step.wav ^
  /resource:assets\slurp.wav,slurp.wav ^
  /resource:assets\burp.wav,burp.wav ^
  /resource:assets\naishu_voice.wav,naishu_voice.wav ^
  /resource:assets\naigou_voice.wav,naigou_voice.wav ^
  /resource:assets\naidan_voice.wav,naidan_voice.wav ^
  /resource:assets\naiji_voice.wav,naiji_voice.wav ^
  /resource:assets\naiji_music.wav,naiji_music.wav ^
  /resource:assets\idle_belly.png,idle_belly.png ^
  /resource:assets\hand_dance1.png,hand_dance1.png ^
  /resource:assets\hand_dance2.png,hand_dance2.png ^
  /resource:assets\hand_dance3.png,hand_dance3.png ^
  /resource:assets\hand_dance4.png,hand_dance4.png ^
  /resource:assets\hand_dance5.png,hand_dance5.png ^
  /resource:assets\hand_dance6.png,hand_dance6.png ^
  /resource:assets\hand_dance7.png,hand_dance7.png ^
  /resource:assets\hand_dance8.png,hand_dance8.png ^
  /resource:assets\hand_dance9.png,hand_dance9.png ^
  /resource:assets\hand_dance10.png,hand_dance10.png ^
  /resource:assets\hand_dance11.png,hand_dance11.png ^
  /resource:assets\hand_dance12.png,hand_dance12.png ^
  /resource:assets\hand_dance13.png,hand_dance13.png ^
  /resource:assets\hand_dance14.png,hand_dance14.png ^
  /resource:assets\hand_dance15.png,hand_dance15.png ^
  /resource:assets\hand_dance16.png,hand_dance16.png ^
  /resource:assets\seq_pose.png,seq_pose.png ^
  /resource:assets\seq_angry.png,seq_angry.png ^
  /resource:assets\seq_phone.png,seq_phone.png ^
  /resource:assets\feed_cheer.png,feed_cheer.png ^
  /resource:assets\sleep_lie1.png,sleep_lie1.png ^
  /resource:assets\sleep_lie2.png,sleep_lie2.png ^
  /resource:assets\sleep_lie3.png,sleep_lie3.png ^
  /resource:assets\sleep_lie4.png,sleep_lie4.png ^
  /resource:assets\sleep_flat.png,sleep_flat.png ^
  /resource:assets\hand_dance_bgm.wav,hand_dance_bgm.wav ^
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
