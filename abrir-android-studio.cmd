@echo off

setlocal

set "PATH=%~dp0.tools\flutter-3.22.3\bin;C:\Program Files\Git\cmd;C:\Program Files\Git\bin;%PATH%"

set "PUB_CACHE=%~dp0.tools\pub-cache"

set "GRADLE_USER_HOME=%~dp0.tools\gradle"

set "ANDROID_HOME=%~dp0.tools\android-sdk"
set "ANDROID_SDK_ROOT=%~dp0.tools\android-sdk"
set "FLUTTER_ROOT=%~dp0.tools\flutter-3.22.3"

for /d %%J in ("%~dp0.tools\java\*") do set "JAVA_HOME=%%~fJ"

start "" "C:\Program Files\Android\Android Studio\bin\studio64.exe" "%~dp0."

