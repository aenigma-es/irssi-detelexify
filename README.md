<!-- -*- mode: markdown; coding: utf-8 -*- -->
# irssi-detelexify
Make Matrix or Telegram gateway users to look like IRC users in irssi.

Instead of
```
12:35 < mx> <Michael> tehdäänpä sit näin :)
```
you will get
```
12:35 < Michael[T]> tehdäänpä sit näin :)
```
if `use_nick_suffix` is `ON`

or you will get
```
12:35 < Michael> [T] tehdäänpä sit näin :)
```
if `use_nick_suffix` is `OFF`

The prefix/suffix `[T]` is configurable and usefull to identify users that
are not real IRC users.

This script also handles joins and parts as when people join and leave the channel. It makes the people visible on that channel for easy tab-completion of the nicks.

## Installation
Place [detelexify.pl](detelexify.pl) under `~/.irssi/scripts/autorun/`
on your irssi server if you want it to be loaded automatically or place
it in your script folder and load it as you load any other script: `/run ~/.irssi/scripts/detelexify.pl`

## Configuration
On first launch the script will create a default configuration in your
irssi folder: a file named `dete_regexp.json` and another file named 
`dete_telex.json`. Look at them if you want, they are standard json files.

To configure the script you can modify the two files above or you can use
the slash commands in the script:

**`/detelexify help`**: See this help in irssi.

**`/detelexify use_nick_suffix`**: Toggle use of nick suffix instead of message prefix:
- if `use_nick_suffix` is ON:  `<nick[T]> message`
- if `use_nick_suffix` is OFF: `<nick> [T] message` *(default)*

**`/detelexify regexp`**: Add/Delete regular-expression, parameters:
- `-id` [regexp-id]
- `-regexp` [regular-expression] *(between singole quotes)*
- `-delete`

**`/detelexify list_regexp`**: List registered regular expressions

**`/detelexify telex`**: Add/Modify telexes, parameters:
- `-id` [telex-id]
- `-network` [Network-Name] *(network must be available in irssi network list)*
- `-channel | -delchannel` [#Channel] *(can be repeated to add multiple channels)*
- `-mask | -delmask` [nick!~user@domain] *(can be repeated to add multiple masks)*
- `-prefix` [Message prefix]
- `-suffix` [Nick suffix]
- `-regexp` [regexp-id]
- `-delete`

**`/detelexify list_telex [telex-id]`**: List telexes, if no telex-id was given list ALL configured telexes

**`/detelexify save_telexes`**: Save all telexes to file *(remember to use this after every config editing)*

**`/detelexify debug`**: Toggle printing of debug infos *(this was usefull only while developing this script)*

Enjoy!

## Security and privacy

The script checks that the Telegram gateway bots are from known networks and from known channels, but you have to trust who built the bots as they could configure the bots to act as any user on the channel they are joined into. This try to solve issue [#3](https://github.com/zouppen/irssi-detelexify/issues/3)

The nicks joined into that channel are not present in your IRC network
in real. Therefore you need to be careful when sending private
messages to those nicks. The messages will be received by someone else
if there's such nickname in the same network. [#4](https://github.com/zouppen/irssi-detelexify/issues/4)
- `use-nick-suffix` was added to mitigate this issue, you always see that a message is from a user not on IRC thanks to the `[T]` prefix/suffix

There is no way to distinguish the person if they is joined the
channel via Matrix or Telegram and real IRC. That's the idea of this script, the
same nickname may be used on both networks and it produces no nickname
pollution if you are using both networks.

Please submit a patch if you fix any of these issues.

