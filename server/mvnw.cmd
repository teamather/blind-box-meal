@REM -----------------------------------------------------------------------------
@REM Licensed to the Apache Software Foundation (ASF) under one
@REM or more contributor license agreements.  See the NOTICE file
@REM distributed with this work for additional information
@REM regarding copyright ownership.  The ASF licenses this file
@REM to you under the Apache License, Version 2.0 (the
@REM "License"); you may not use this file except in compliance
@REM with the License.  You may obtain a copy of the License at
@REM
@REM    http://www.apache.org/licenses/LICENSE-2.0
@REM
@REM Unless required by applicable law or agreed to in writing,
@REM software distributed under the License is distributed on an
@REM "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
@REM KIND, either express or implied.  See the License for the
@REM specific language governing permissions and limitations
@REM under the License.
@REM -----------------------------------------------------------------------------

@REM -----------------------------------------------------------------------------
@REM Apache Maven Wrapper startup batch script, version 3.2.0
@REM
@REM Optional ENV vars
@REM   MVNW_REPOURL - repo url base for downloading Maven distribution
@REM   MVNW_USERNAME/MVNW_PASSWORD - user and password for downloading Maven
@REM   MVNW_VERBOSE - true: enable verbose log; others: silence the output
@REM -----------------------------------------------------------------------------

@IF "%__MVNW_ARG0_NAME__%"=="" (SET __MVNW_ARG0_NAME__=%~nx0)
@SET __MVNW_CMD__=
@SET __MVNW_ERROR__=
@SET __MVNW_PSMODULEP_SAVE=%PSModulePath%
@SET PSModulePath=
@FOR /F "usebackq tokens=1* delims==" %%A IN (`powershell -noprofile -executionpolicy bypass -command "& {$script='%__MVNW_ARG0_NAME__%'; $regkey='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.cmd\OpenWithList'; if (Test-Path $regkey) { (Get-ItemProperty $regkey).a } }"`) DO @(
  IF "%%A"=="" SET __MVNW_CMD__=%%B
)
@IF NOT "%__MVNW_CMD__%"=="" (
  CALL "%__MVNW_CMD__%" %*
  SET MVNW_ERRORLEVEL=%ERRORLEVEL%
  GOTO end
)

@SET JAVA_EXE=java.exe
@%JAVA_EXE% -version >NUL 2>&1
@IF ERRORLEVEL 1 (
  SET __MVNW_ERROR__=ERROR: JAVA_HOME is not set and no 'java' command could be found in your PATH.
  GOTO error
)

@REM Find project base dir
@SET MAVEN_PROJECTBASEDIR=%MAVEN_BASEDIR%
@IF NOT "%MAVEN_PROJECTBASEDIR%"=="" goto endDetectBaseDir

@SET EXEC_DIR=%CD%
@SET WDIR=%EXEC_DIR%
:findBaseDir
@IF EXIST "%WDIR%\.mvn\wrapper\maven-wrapper.jar" (
  SET MAVEN_PROJECTBASEDIR=%WDIR%
  goto endDetectBaseDir
)

@cd ..
@IF "%WDIR%"=="%CD%" (
  SET MAVEN_PROJECTBASEDIR=%EXEC_DIR%
  goto endDetectBaseDir
)
@SET WDIR=%CD%
@goto findBaseDir

:endDetectBaseDir
@SET MAVEN_JAVA_EXE="%JAVA_EXE%"
@SET WRAPPER_JAR="%MAVEN_PROJECTBASEDIR%\.mvn\wrapper\maven-wrapper.jar"
@SET WRAPPER_LAUNCHER=org.apache.maven.wrapper.MavenWrapperMain

@%MAVEN_JAVA_EXE% %JVM_CONFIG_MAVEN_PROPS% %MAVEN_OPTS% %MAVEN_DEBUG_OPTS% -classpath %WRAPPER_JAR% "-Dmaven.multiModuleProjectDirectory=%MAVEN_PROJECTBASEDIR%" %WRAPPER_LAUNCHER% %MAVEN_CONFIG% %*
@SET MVNW_ERRORLEVEL=%ERRORLEVEL%
@IF NOT "%MVNW_ERRORLEVEL%"=="0" GOTO error
@goto end

:error
@SET ERROR_CODE=%MVNW_ERRORLEVEL%
@IF NOT "%__MVNW_ERROR__%"=="" echo %__MVNW_ERROR__%
@EXIT /B %ERROR_CODE%

:end
@SET PSModulePath=%__MVNW_PSMODULEP_SAVE%
@SET __MVNW_PSMODULEP_SAVE=
@EXIT /B %MVNW_ERRORLEVEL%
