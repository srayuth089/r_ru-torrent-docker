<?php
// ruTorrent v5.x configuration

// SCGI — access rtorrent via Unix socket
$scgi_port = 0;
$scgi_host = "unix:///run/rtorrent/rpc.socket";

// Paths to external programs
$pathToExternals = array(
    "php"       => '/usr/bin/php',
    "curl"      => '/usr/bin/curl',
    "gzip"      => '/bin/gzip',
    "id"        => '/usr/bin/id',
    "python"    => '/usr/bin/python3',
    "stat"      => '/usr/bin/stat',
);

// Logging
$log_file = '/var/log/apache2/rutorrent-error.log';

// Locally hosted mode
$localHostedMode = true;

// Temp directory
$tempDirectory = null;

// Top level directory for file browser
$topDirectory = '/srv/rtorrent';

// Diagnostics
$al_diagnostic = true;
$do_diagnostic = true;

// Plugins
$enabledPlugins = array("httprpc", "screenshots", "mediainfo");
