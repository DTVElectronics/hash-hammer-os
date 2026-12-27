HASH HAMMER - SETUP DRIVE

You don't have to put anything here. Put the card into the miner, switch it
on and wait about 2 minutes.

FIND YOUR MINER
Look for a device called "hh-" and six letters or digits in your router's
list, then open this in a browser (with the address you found):

    http://ADDRESS:8124

NOTHING HAPPENS?
1. No blinking green light on the small computer board: the system does not
   start. Check the 12 V supply, push the card in fully, or write the card
   again.
2. The light blinks but no web page: check the network cable. Leave the miner
   on for 5 minutes, switch it off, and put this card into a PC. The file
   MINER-STATUS.txt on this drive says the address and what is wrong.

OPTIONAL: FILES THE MINER PICKS UP FROM THIS DRIVE WHEN IT STARTS

  a public SSH key (a file ending in .pub, or authorized_keys)
      To log in from a terminal as "hhadmin". Several files are used
      together. They replace the keys installed before. The result is written
      to SSH-RESULT.txt on this drive. Never copy your private key (the
      file without .pub) here.

  a settings backup (.hhbackup)
      The web page then offers to restore it. You need its passphrase.

The miner takes the files off this drive after it has read them.
