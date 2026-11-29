# tetra
**tetra** is a script for monome norns and grid.

Use the grid to create and interact with sound objects called tetras.  
Each tetra makes a sound that can be played manually or sequentially.  
Sequences are created from groups of adjacent tetras.

## Tetras

Tetras are formed on the grid by four adjacent keys, excluding diagonals.  
There are 7 possible shapes (think tetris): I, O, T, L, J, S, Z.  
Some shapes have two or four possible orientations.  

### Playing tetras
When a tetra is completed, it starts to act as a single button on the grid: pressing any one of its keys  
will activate it and trigger a sound. The sound is determined by the shape of the tetra.  
This script uses the [n.b. voice library](https://llllllll.co/t/n-b-et-al-v0-1/60374), and each shape can
be associated with any installed n.b. voice.  
The initial note played by the tetra is chosen randomly from the scale specified in the PARAMETERS>>EDIT menu.  

### Adjusting tetras
There are several possible adjustments to the sound of a tetra: note, send, volume, ratchet and iteration,  
which can be changed by selecting a tetra and turning the encoders (E1 note, E2 volume, E3 send)  
or pressing the buttons on the norns.  
The ratchet and iteration only take effect when the tetra is played in a sequence (see Groups, below).  
The last tetra to be pressed will remain selected.  
If a tetra is held while turning the encoders, its note is played again with each change, so that it can be previewed.  

### FX sends
The send of a tetra sets how much of its sound goes to an effect, using the [fx mod](https://github.com/sixolet/fx)  
(for example [fx delay](https://github.com/sixolet/fx_delay)). The fx send parameter, in the PARAMETERS>>EDIT>>FX menu,  
chooses whether tetras use _send a_ or _send b_; set the slot of the effect to the same send.  
The send of each tetra replaces the send setting of its voice. Only the [emplaitress](https://github.com/sixolet/emplaitress)  
and [polyperc](https://github.com/dstroud/nb_polyperc) voices have fx sends, so the send has no effect on other voices.  

### Moving and deleting tetras
To move a tetra, press and hold a key on it, and then press another key at the destination.  
Tetras can not overlap, or go outside the bounds of the grid.  
Any lit keys, which are not part of a tetra, will also prevent a tetra from moving to that position.  

To delete a tetra, press and hold **three** of its keys.  
To delete all tetras, press and hold any two diagonally opposite corner-keys on the grid.  

## Groups

A group is created when two or more tetras are adjacent to each other by at least one key.  
Tetras in a group are played sequentially, in the order they were added to the group.  
The last tetra to be added will play after all the other tetras in the group.  
If a tetra adjoins two or more exisiting sequences, the sequences are merged into one.  
If deleting or moving a tetra splits a group, new groups are created from the remaining tetras.  

The rate at which the sequence is played can be adjusted from the parameters clock menu.  
To start or stop the sequence, press and hold any two adjacent corner-keys on the grid. 
 
### Ratchets, iterations and rests
The ratchet and iteration values of a tetra are displayed on the screen when a tetra is selected,  
in the form "play (ratchet) times every (iteration) loops".  
For example, a ratchet of 2 and an interation of 3 will play the tetra twice every 3 loops. 
Pressing the norns K2 and K3 buttons will increase ratchet and iteration values, and loop back after the
maximum value, which can be set in the parameters menu. Pressing both buttons simultaneously will reset the values to 1.  

A ratchet of 0 turns the tetra into a _rest_, which is never played ("play 0 times").  
Pressing K2 after the maximum ratchet loops back to 0.  
Rests can be particularly useful to allow long monophonic notes to play out in a sequence without being cut off.  

## Arc

An arc can be used to adjust the selected tetra, and shows its values on the rings.  
The rings go dark when no tetra is selected.  

- Ring 1 (next to the arc key): the ratchet and iteration. The ring is divided into a section for each loop  
of the iteration, and each section is divided into _max ratchet_ steps, with a mark on each step the tetra plays.  
While the sequence plays, the current loop is lit up, and the marks light up as the tetra plays.  
When the tetra is a rest, its loops are shown without any marks, and are not lit up.  
Turning the ring changes the ratchet, and pressing the arc key changes the iteration, like K3.  
Holding the arc key while turning the ring _rotates_ the steps the tetra plays on, one step at a time,  
across all the loops of the iteration. For example, with a max ratchet of 4, an iteration of 2 and a ratchet of 3,  
rotating moves `[....][|||.]` to `[....][.|||]` to `[|...][..||]`, and so on.  
This is the only adjustment that can't be made with the norns controls. K2 + K3 resets the rotation.  
- Ring 2: send  
- Ring 3: volume  
- Ring 4: note, with a mark on the root note of each octave  


## Requirements

- monome norns or norns shield
- monome grid or compatible device (any size should work,
but have only been tested with 128 grid)
- [n.b. voices](https://llllllll.co/t/n-b-et-al-v0-1/60374/155)  
- optional: monome arc (tested with the 2025 edition)
- optional: [fx mod](https://github.com/sixolet/fx) and one or more effects, for the fx sends

## Installation

1. Install via maiden from the project manager, or manually by running 
    ;install https://github.com/nvillar/tetra

2. [Install one or more n.b. voices](https://llllllll.co/t/n-b-et-al-v0-1/60374/155)  
Enable each voice in SYSTEM>>MODS and restart. The [emplaitress](https://github.com/sixolet/emplaitress) and [polyperc](https://github.com/dstroud/nb_polyperc) voices  
are recommended as a starting point. MIDI is supported by n.b. out of the box.  

3. Go to the parameters menu and select the voice for each tetra shape. Two PSET files
are included with the script, which can be loaded from the PARAMETERS>>PSET menu (make sure you have installed and enabled the necessary voices first):    
    - polyemp: uses the [emplaitress](https://github.com/sixolet/emplaitress) and [polyperc](https://github.com/dstroud/nb_polyperc) voices  
    - mannequins: uses the [emplaitress](https://github.com/sixolet/emplaitress), [crow](https://github.com/sixolet/nb_crow), [just friends](https://github.com/sixolet/nb_jf), and [W/Syn](https://github.com/sixolet/nb_wsyn) voices

## Thank you

Thank you the monome community, especially @tehn, @dndrks for the study material,  
@tyleretters for the nornsilerplate, and @sixolet for the n.b. voice library.





