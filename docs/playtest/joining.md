# Join your Stone and Embers playtest

**Choose one host and one joiner.** The host starts the world and keeps it open and saved on their PC. Start recording your screens before trying to connect so the recording captures any trouble getting in.

1. **Both players** download the same Windows playtest zip from the developer. Extract the whole zip, then open `StoneAndEmbers.exe` in the extracted folder. Keep `StoneAndEmbers.pck` beside it. Windows may show a SmartScreen warning because the build is unsigned. If the download or warning is unexpected, check with the developer before continuing.
2. **Host** selects **New game**, ticks **Host for co-op (others can join this world)** and selects **Start**. A Windows Firewall prompt may appear the first time you host. Confirm it names the game you just opened and allow the game on the network you're using for the test. If you can't allow it, ask the developer. If you're already in a world, use **Esc → Co-op... → Host this game**.
3. **Host** opens **Esc → Co-op...**, selects **Copy invite** and pastes the message into a private chat with the joiner. If the game is still making the invite, wait for its address and try again. If you set a **Password**, send it separately. An invite using a home network address works on the same network. A Tailscale invite requires both players on the host's Tailscale network.
4. **Joiner** selects **Join a co-op game** on the start screen. Enter a name different from the host's in **Your name**, paste just the address from the invite into **Host address**, fill **Password** if the host set one, and select **Join**. If the host gave you an address and a separate port, enter the number in **Port**. If the address already ends in a port, paste it as given, for example `203.0.113.5:2456`. **Connected. Loading the host's world...** means the connection worked and the world is still loading.

## If you can't get in

| Message or symptom | What to try |
| --- | --- |
| **Type the host's address** or **That address is this computer** | Use the address from the host's invite. Replace the whole contents of **Host address**. |
| **The number after the colon is the port** | Recopy the address. If typing a separate port, use the host's number in **Port**. |
| **Could not connect**, **Could not reach**, or **no answer from the host** | Check that the host is still in the world and hosting, then recopy the invite. A home network address only works on that network. For an internet invite, the host may need help with the game's firewall permission or the UDP port on the router. Ask the developer if you are unsure. |
| **Could not host on port** | Close any extra copy of the game and try once more. Send the exact port error if it returns. |
| **Different version**, **different build**, **game data is different**, or **did not send its player key** | Both players should extract and launch the same playtest download and use the same mods, if the developer supplied any. Some messages mention **Update**, which may be unavailable on a playtest build. |
| **This game has a password**, **Wrong password**, or **Too many wrong passwords** | Check the password privately with the host. If a wait time is shown, wait that long before trying again. |
| **Someone called … is already playing** or **another player's character** | Use a different **Your name**. If you were trying to return as your own character, tell the developer which message you saw. |
| **The host's world did not arrive whole** or **the connection was lost** | Check that the host is still hosting and retry once. If the world is still loading, wait within the 15-minute limit. |
| Refused because you are out of a one-life world | Tell the developer. That save will keep the character out. |

**Stop after 15 minutes if you're still unable to play together.** Call the developer and show them where you got stuck. You can continue the test after they help.

## What to send back

Send the screen recordings and any saved bug reports to the developer privately. In play, press **F8**, describe what happened and select **Save report**. If you are back at the start screen, select **Report a bug**. Use **Open folder** after saving to find the report text and any screenshot in the game's `bug_reports` folder. The game saves these files on your PC. Send them yourself, and keep invite addresses and passwords out of public posts.
