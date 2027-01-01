use strict;
use Irssi;
use JSON::PP;
use Data::Dumper;
use Text::ParseWords;
use List::Util qw(first);
use vars qw($VERSION %IRSSI);

$VERSION = '0.1.4';
%IRSSI = (
    authors => 'Joel "Zouppen" Lehtonen, aenigma "Eremita Solitario"',
    contact => 'joel.lehtonen+telex@iki.fi',
    name    => 'detelexify',
    description => 'Alters nickname prefixes coming from a Matrix or Telegram gateway to real nicknames',
    license => 'GPLv3',
    url     => 'https://github.com/zouppen/irssi-detelexify',
    changed => '2026-08-24',
);

# https://github.com/aenigma-es/irssi-detelexify

# settings
$Data::Dumper::Terse = 1;
$Data::Dumper::Useqq = 1;
Irssi::settings_add_bool($IRSSI{'name'}, 'dete_debug', 0);
Irssi::settings_add_bool($IRSSI{'name'}, 'dete_nick_suffix', 0);
my $regexp_file = Irssi::get_irssi_dir() . '/dete_regexp.json';
my $telex_file = Irssi::get_irssi_dir() . '/dete_telex.json';

# read
my $flag_debug=Irssi::settings_get_bool('dete_debug');
my $flag_nick_suffix=Irssi::settings_get_bool('dete_nick_suffix');

# === List of known regexp
# These are the regexps used to extract real nick and message
# from the "BOT" that send them from Telegram (or Matrix, or whatever)
# If file is not existant a default one will be created
my %regexp_formats = load_regexp_config();

# === Identities of Telegram gateways
# These are the identifications of the BOTS allowed to send
# messages on behalf of the user
# If file is not existant a default one will be created
my @telex_nicks = load_telex_config();

# === Some useful functions
sub message {
    my ($msg) = @_;
    print CLIENTCRAP "%G".$IRSSI{name}."%n: ".$msg;
}

sub debug {
    my ($msg) = @_;
    print CLIENTCRAP "%B".$IRSSI{name}."-debug%n: ".$msg;
}

sub alert {
    my ($msg) = @_;
    print CLIENTCRAP "%R".$IRSSI{name}."-alert%n: ".$msg;
}

# === Save config object in json format
sub save_json_config {
    my ($data_ref, $file_ref) = @_;
    open my $fh, '>:encoding(UTF-8)', $file_ref or do {
        alert("Error while writing to file $file_ref: $!");
        return;
    };
    my $js = JSON::PP->new->utf8->pretty(1)->canonical(1);
    $fh->print($js->encode($data_ref));
    close $fh;
}

# === Load regexps from external config file
sub load_regexp_config {
    my %regexp_formats;

    if (-e $regexp_file) {
        open my $fh, '<:encoding(UTF-8)', $regexp_file or do {
            alert("Cannot open file $regexp_file: $!");
            return ();
        };
        my $js = JSON::PP->new->utf8->pretty(1)->canonical(1);
        local $/; # Slurp mode to read full file
        eval { %regexp_formats = %{ $js->decode(<$fh>) }; };
        close $fh;
        if ($@) {
            alert("Error while parsing JSON: $@");
        }
    } else {
        message("Creating default $regexp_file file...");
        %regexp_formats = (
            'regexp00' => '([^ ]*) :<([^>]*)> (.*)',
            'regexp01' => '([^ ]*) :\[Telegram\] <([^>]*)> (.*)',
        );
        save_json_config(\%regexp_formats, $regexp_file);
    }
    return %regexp_formats;
}

# === Load telex configuration from external config file
sub load_telex_config {
    my @telex_nicks;

    if (-e $telex_file) {
        open my $fh, '<:encoding(UTF-8)', $telex_file or do {
            alert("Cannot open file $telex_file: $!");
            return ();
        };
        my $js = JSON::PP->new->utf8->pretty(1)->canonical(1);
        local $/; # Slurp mode to read full file
        eval { @telex_nicks = @{ $js->decode(<$fh>) }; };
        close $fh;
        if ($@) {
            alert("Error while parsing JSON: $@");
        }
    } else {
        message("Creating default $telex_file file...");
        my @telex_nicks = (
            {
                'id'         => 'tele00',
                'network'    => 'IrcNetworkNameOnIrssi',
                'masks'      => [
                    'TestBOT!~TestBOT@TestBOT.host.net',
                    'TestBOT!~TestBOT@TestBOT.otherhost.net',
                ],
                'regexp'     => 'regexp00',
                'channels'   => ['#TestChannel'],
                'msgprefix'  => '[T]',
                'nicksuffix' => '[T]',
            }
        );
        save_json_config(\@telex_nicks, $telex_file);
    }
    return @telex_nicks;
}

# === Toggle nick suffix / message prefix
sub toggle_nicksuffix {
    if ($flag_nick_suffix) {
        $flag_nick_suffix = 0;
        message("Nick Suffix DISABLED");
    } else {
        $flag_nick_suffix = 1;
        message("Nick Suffix ENABLED");
    }
    # Set bool and alert user to save
    Irssi::settings_set_bool('dete_nick_suffix', $flag_nick_suffix);
    message("Remember to save irssi setting with /save if needed");
}

# === CMD regexp
sub cmd_regexp {
    # Init
    my $id = '';
    my $delete = '';
    my $regexp = '';
    # read params...
    while (my $p = shift(@_)) {
           if ($p eq '-id') { $id = shift(@_) }
        elsif ($p eq '-regexp') { $regexp = shift(@_) }
        elsif ($p eq '-delete') { $delete = 'YES' }
    }

    # Is id empty?
    if ($id eq '') {
        alert("ID is missing!");
        return;
    }

    # Delete before adding so we can simulate overwrite
    if (($id) and ($delete eq 'YES')) {
        delete($regexp_formats{$id});
        message("Regexp $id removed from the list, if it was there.");
    }

    # Add regexp if possible
    if (($id) and ($regexp)) {
        if (exists $regexp_formats{$id}) {
            alert("Regexp id already in the list.");
        } else {
            # add new regexp to the list and save
            $regexp_formats{$id} = $regexp;
            message("Regexp $id added to the list.");
            list_regexp();
            save_json_config(\%regexp_formats, $regexp_file);
            message("Regexp list saved to config file.");
        }
    } else {
        if ($delete ne 'YES') {
            alert("Error while adding regexp, something missing");
        } else {
            list_regexp();
            save_json_config(\%regexp_formats, $regexp_file);
            message("Regexp list saved to config file.");
        }
    }
}

# === LIST regexp
sub list_regexp {
    message(" ");
    message("Available regexps:");
    foreach my $key (sort keys %regexp_formats) {
        message("$key : $regexp_formats{$key}");
    }
}

# === CMD telex
sub cmd_telex {
    # Init
    my $id = '';
    my $network = '';
    my @channels = ();
    my @delchannels = ();
    my @masks = ();
    my @delmasks = ();
    my $prefix = '';
    my $suffix = '';
    my $regexp = '';
    my $delete = '';
    # Read params...
    while (my $p = shift(@_)) {
           if ($p eq '-id') { $id = shift(@_) }
        elsif ($p eq '-network') { $network = shift(@_) }
        elsif ($p eq '-channel') { push @channels, shift(@_) if @_ }
        elsif ($p eq '-delchannel') { push @delchannels, shift(@_) if @_ }
        elsif ($p eq '-mask') { push @masks, shift(@_) if @_ }
        elsif ($p eq '-delmask') { push @delmasks, shift(@_) if @_ }
        elsif ($p eq '-prefix') { $prefix = shift(@_) }
        elsif ($p eq '-suffix') { $suffix = shift(@_) }
        elsif ($p eq '-regexp') { $regexp = shift(@_) }
        elsif ($p eq '-delete') { $delete = 'YES' }
    }

    # Is id not empty?
    if ($id eq '') {
        alert("ID is missing!");
        return;
    }

    # If we have to delete
    if (($id) and ($delete eq 'YES')) {
        my $found_index = -1;
        # Search index of the item to remove
        for my $i (0 .. $#telex_nicks) {
            if ($telex_nicks[$i]{'id'} eq $id) {
                $found_index = $i;
                last;
            }
        }
        if ($found_index != -1) {
            splice(@telex_nicks, $found_index, 1);
            message("Deleted id: $id");
            alert("Remember to save with '/detelexify save_telexes'");
        } else {
            message("$id not found. Cannot delete it.");
        }
        return;
    }

    # Does the id exists?
    my $found = first { $_->{'id'} eq $id } @telex_nicks;

    if ($found) {
        message("Updating id: $id");
        if ($network) { $found->{'network'} = $network }
        if ($#channels >= 0) { push @{$found->{'channels'}}, @channels }
        if ($#delchannels >= 0) {
            foreach my $chan (@delchannels) {
                @{$found->{'channels'}} = grep {$_ ne $chan} @{$found->{'channels'}};
            }
        }
        if ($#masks >= 0) { push @{$found->{'masks'}}, @masks }
        if ($#delmasks >= 0) {
            foreach my $mask (@delmasks) {
                @{$found->{'masks'}} = grep {$_ ne $mask} @{$found->{'masks'}};
            }
        }
        if ($prefix) { $found->{'msgprefix'} = $prefix }
        if ($suffix) { $found->{'nicksuffix'} = $suffix }
        if ($regexp) { $found->{'regexp'} = $regexp }
    } else {
        message("Adding id: $id");
        # Push to telex list
        push @telex_nicks,
            {
                'id'         => $id,
                'network'    => $network,
                'channels'   => [@channels],
                'masks'      => [@masks],
                'msgprefix'  => $prefix || '[T]',
                'nicksuffix' => $suffix || '[T]',
                'regexp'     => $regexp,
            };
    }
    # List
    list_telex($id);
    alert("Remember to save with '/detelexify save_telexes'");
}

# === LIST telex
sub list_telex {
    message(" ");
    my ($telex_id) = @_;
    message("Available telexes:") if $telex_id eq '';
    my $first=1;
    foreach my $t (@telex_nicks) {
        if (($t->{id} eq $telex_id) or ($telex_id eq '')) {
            message("---") if not $first;
            message("id ...........: $t->{id}");
            message("network ......: $t->{network}");
            message("channels .....: ".join(', ', @{$t->{channels}}));
            message("masks ........:\n -> ".join("\n -> ", @{$t->{masks}}));
            message("msg prefix ...: $t->{msgprefix}");
            message("nick suffix ..: $t->{nicksuffix}");
            message("regexp .......: $t->{regexp}");
            $first=0;
        }
    }
}

# === Show help
sub show_help() {
    my $help=$IRSSI{name}." version: $VERSION
Commands:
/$IRSSI{name} use_nick_suffix
  Toggle use of nick suffix instead of message prefix:
  if ON:  <nick[T]> message
  if OFF: <nick> [T] message
/$IRSSI{name} regexp
  Add/Delete regular-expression:
    -id [regexp-id]
    -regexp [regular-expression] (between singole quotes)
    -delete
/$IRSSI{name} list_regexp
  List registered regular expressions
/$IRSSI{name} telex
  Add/Modify telex:
    -id [telex-id]
    -network [Network-Name]
    -channel|-delchannel [#Channel] (can be repeated to add multiple chans)
    -mask|-delmask [nick!~user\@domain] (can be repeated to add multiple masks)
    -prefix [Message prefix]
    -suffix [Nick suffix]
    -regexp [regexp-id]
    -delete
/$IRSSI{name} list_telex [telex-id]
  List telexes, if no telex-id was given list ALL telexes
/$IRSSI{name} save_telexes
  Save all telexes to file
/$IRSSI{name} debug
  Toggle printing of debug infos
";
    my $text = '';
    foreach (split(/\n/, $help)) {
        $_ =~ s/^\/(.*)$/%9\/$1%9/;
        $text .= $_."\n";
    }
    print CLIENTCRAP $text;
}

# === Toggle debug messages, useful only while developing
sub toggle_debug {
    if ($flag_debug) {
        $flag_debug = 0;
        alert("DEBUG Disabled");
    } else {
        $flag_debug = 1;
        alert("DEBUG Enabled");
    }
}

# === Check mask with configured ones to see if message
# should be rewritten and if it is coming from Telegram (or whatever)
sub find_mask {
    my ( $server, $target, $nick, $address ) = @_;
    if ($flag_debug) {
        debug("find_mask():: chatnet..: $server->{chatnet}");
        debug("find_mask():: target...: $target");
        debug("find_mask():: nick.....: $nick");
        debug("find_mask():: address..: $address");
    };
    # Search for valid nick/network/mask
    foreach my $telex_nick (@telex_nicks) {
        # If right Network and right Channel
        if ($flag_debug) {
            debug("find_mask():: network...: $telex_nick->{network}");
            debug("find_mask():: channels..: @{$telex_nick->{channels}}");
        };
        if ((lc($telex_nick->{network}) == lc($server->{chatnet})) and (grep(/$target$/i, @{$telex_nick->{channels}}) )) {
            if ($flag_debug) {
                debug("find_mask():: Right network and channel!");
            };
            # If right mask
            foreach my $mask (@{$telex_nick->{masks}}) {
                if ($flag_debug) {
                    debug("find_mask():: Checking mask..: $mask");
                };
                if ( $server->mask_match_address($mask, $nick, $address) ) {
                    if ($flag_debug) {
                        debug("find_mask():: Mask matches!");
                    };
                    return $telex_nick;
                }
            }
        }
    }
    if ($flag_debug) {
        debug("find_mask():: Mask does NOT match!");
    };
    return undef;
}

# === PRIVMSG
sub privmsg {
    my ($server, $data, $nick, $address) = @_;

    # Separate target from message
    my ($target, $message) = split(/ :/, $data, 2);

    # Trim target, maybe this is useless
    $target =~ s/^\s+|\s+$//g;

    # Debug
    if ($flag_debug) {
        debug("privmsg():: data........: " . Data::Dumper::qquote($data));
    }

    # Check if ident matches the Telegram gateway.
    my $telex_nick = find_mask($server, $target, $nick, $address);
    if (defined $telex_nick && ref $telex_nick eq 'HASH') {
        my ($chan, $real_nick, $real_msg) = ($data =~ /$regexp_formats{$telex_nick->{regexp}}/);

        # Clear nick from formatting codes
        $real_nick = Irssi::strip_codes($real_nick);

        # Add a prefix to msgs or a suffix to the nick to make
        # evident that this is not a real user
        if ($flag_nick_suffix) {
            # Add a suffix to the nick
            $real_nick = join("", $real_nick, $telex_nick->{nicksuffix});
        } else {
            # Add a prefix to the message
            $real_msg = join(" ", $telex_nick->{msgprefix}, $real_msg);
        }

        # Debug
        if ($flag_debug) {
            debug("privmsg():: chan........: $chan");
            debug("privmsg():: real_nick...: " . Data::Dumper::qquote($real_nick));
            debug("privmsg():: real_msg....: " . Data::Dumper::qquote($real_msg));
            debug("privmsg():: address.....: $address");
            debug("privmsg():: regexp......: $regexp_formats{$telex_nick->{regexp}}");
        }

        # Check if content matches.
        if (defined $chan && defined $real_nick && defined $real_msg) {
            if ($real_msg eq '<left_chat_participant>') {
                # Produce part event and suppress the message
                Irssi::signal_emit("event part", $server, $chan, $real_nick, $address);
                Irssi::signal_stop();
            } else {
                # Join a participant if it's not already joined
                if (!defined $server->channel_find($chan)->nick_find($real_nick)) {
                    Irssi::signal_emit("event join", $server, $chan, $real_nick, $address);
                }

                # Then process the actual message
                if ($real_msg eq '<new_chat_participant>') {
                    # Suppress the join message
                    Irssi::signal_stop();
                } else {
                    # Incoming message. Mangle the nick and message
                    my $real_data = $chan.' :'.$real_msg;
                    Irssi::signal_continue($server, $real_data, $real_nick, $address);
                }
            }
        }
    }
}

# === Command processor
sub cmd_detelexify {
    my ($args, $server, $witem) = @_;
    my @arg = quotewords('\s+', 0, $args);

    if ($arg[0] eq 'use_nick_suffix') {
        toggle_nicksuffix();
    } elsif ($arg[0] eq 'regexp') {
        shift @arg;
        cmd_regexp(@arg);
    } elsif ($arg[0] eq 'list_regexps') {
        list_regexp();
    } elsif ($arg[0] eq 'telex') {
        shift @arg;
        cmd_telex(@arg);
    } elsif ($arg[0] eq 'list_telexes') {
        shift @arg;
        list_telex(@arg);
    } elsif ($arg[0] eq 'save_telexes') {
        shift @arg;
        save_json_config(\@telex_nicks, $telex_file);
        message("Telexes saved to config file.");
    } elsif ($arg[0] eq 'help') {
        show_help();
    } elsif ($arg[0] eq 'debug') {
        toggle_debug();
    }

}

# === Commands
Irssi::command_bind('detelexify', \&cmd_detelexify);
Irssi::command_bind('detelexify use_nick_suffix', \&cmd_detelexify);
Irssi::command_bind('detelexify help', \&cmd_detelexify);

Irssi::command_bind('detelexify regexp', \&cmd_detelexify);
Irssi::command_bind('detelexify list_regexps', \&cmd_detelexify);

Irssi::command_bind('detelexify telex', \&cmd_detelexify);
Irssi::command_bind('detelexify list_telexes', \&cmd_detelexify);
Irssi::command_bind('detelexify save_telexes', \&cmd_detelexify);

Irssi::command_bind('detelexify debug', \&cmd_detelexify);

# === Signal hooks
Irssi::signal_add('event privmsg', 'privmsg');

# === Announce script
message("Script version ".$VERSION." loaded, /detelexify help for help");


# vim: set expandtab tabstop=4 shiftwidth=4:

