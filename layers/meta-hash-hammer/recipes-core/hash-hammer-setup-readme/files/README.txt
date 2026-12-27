HASH HAMMER - SETUP DRIVE

You don't have to put anything here. Put the card into the miner, switch it
on and wait about 2 minutes. The green light on the small computer board
blinks when the system runs.

FIND YOUR MINER
Look for a device called "hh-" and six letters or digits in your router's
list, then open this in a browser (with the address you found):

    http://ADDRESS:8124

OPTIONAL: FILES THE MINER PICKS UP FROM THIS DRIVE WHEN IT STARTS

  authorized_keys or id_ed25519.pub
      Your PUBLIC SSH key, to log in from a terminal as "hhadmin".
      A new file replaces the keys installed before. The result is written
      to SSH-RESULT.txt on this drive. Never copy your private key (the
      file without .pub) here.

  a settings backup (.hhbackup)
      The web page then offers to restore it. You need its passphrase.

The miner takes the files off this drive after it has read them.
