@echo off
:: Configure Microsoft Tools for gitprofile
:: Redirects all tooling to D: where possible (C: was full)

set "DOTNET_SDK_DIR=D:\dotnet"
set "DOTNET_RUNTIME=C:\Program Files\dotnet"
set "MSBUILD_DIR=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\MSBuild\Current\Bin\amd64"
set "VS_BUILDTOOLS=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools"
set "NUGET_CACHE=D:\nuget-cache"
set "DOTNET_CLI_HOME=D:\dotnet-cli"

:: Create directories
if not exist "%NUGET_CACHE%" mkdir "%NUGET_CACHE%"
if not exist "%DOTNET_CLI_HOME%" mkdir "%DOTNET_CLI_HOME%"

:: Set environment variables (session)
set "DOTNET_ROOT=%DOTNET_SDK_DIR%"
set "DOTNET_CLI_HOME=%DOTNET_CLI_HOME%"
set "NUGET_PACKAGES=%NUGET_CACHE%"
set "MSBUILD_EXE_PATH=%MSBUILD_DIR%\MSBuild.exe"
set "VS170COMNTOOLS=%VS_BUILDTOOLS%"
set "DOTNET_ROLL_FORWARD=Major"

:: Prepend D:\dotnet to PATH
set "PATH=%DOTNET_SDK_DIR%;%PATH%"

echo ========================================
echo  Microsoft Tools Environment Configured
echo ========================================
echo DOTNET_ROOT      = %DOTNET_ROOT%
echo DOTNET_CLI_HOME  = %DOTNET_CLI_HOME%
echo NUGET_PACKAGES   = %NUGET_PACKAGES%
echo MSBUILD_EXE_PATH = %MSBUILD_EXE_PATH%
echo VS170COMNTOOLS   = %VS170COMNTOOLS%
echo PATH             = %PATH%
echo ========================================

:: Verify tools
echo.
echo Verifying Microsoft tools...
"%DOTNET_SDK_DIR%\dotnet.exe" --version
"%MSBUILD_DIR%\MSBuild.exe" /version
winget --version
docker --version

echo.
echo Microsoft tools configuration complete.
