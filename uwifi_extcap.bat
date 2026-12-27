@echo off
rem Wireshark on Windows runs only .exe/.bat extcaps; this starts the
rem uwifi_extcap Python script in the same folder.
where /q py && (py -3 "%~dp0uwifi_extcap" %* & exit /b)
python "%~dp0uwifi_extcap" %*
