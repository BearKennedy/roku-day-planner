' Entry point for the screensaver build. Roku starts it when the remote is idle,
' and any key press closes it. Roku doesn't allow Main() in a screensaver, so
' scripts/build.ps1 packs only one of the two entry points into each zip.
sub RunScreenSaver()
    ShowPlanner()
end sub
