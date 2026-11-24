@echo off
setlocal
set "PATH=%~dp0.tools\flutter-3.22.3\bin;C:\Program Files\Git\cmd;%PATH%"
set "PUB_CACHE=%~dp0.tools\pub-cache"
set "FLUTTER_SUPPRESS_ANALYTICS=true"
set "CI=true"
set "APPDATA=%~dp0.tools\user-config"
set "GRADLE_USER_HOME=%~dp0.tools\gradle"
set "ANDROID_HOME=%~dp0.tools\android-sdk"
set "ANDROID_USER_HOME=%~dp0.tools\android-user\.android"
set "ANDROID_SDK_HOME=%~dp0.tools\android-user"
set "JAVA_TOOL_OPTIONS=-Duser.home=%~dp0.tools\android-user"
for /d %%J in ("%~dp0.tools\java\*") do set "JAVA_HOME=%%~fJ"
if not exist "%APPDATA%" mkdir "%APPDATA%"
call "%~dp0.tools\flutter-3.22.3\bin\flutter.bat" %*
exit /b %errorlevel%
