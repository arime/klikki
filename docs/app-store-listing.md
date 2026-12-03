# App Store listing

The text and answers in App Store Connect for Klikki 1.0. Limits are App Store Connect's. `scripts/appstore.sh push` sets them from this file, except the App privacy answers, the App Review contact and the Apple silicon Mac setting, which are set by hand.

## App information

| Field              | Value                                          |
| ------------------ | ---------------------------------------------- |
| Name (30)          | Klikki Metronome                               |
| Subtitle (30)      | Setlists and backing tracks                    |
| Primary category   | Music                                          |
| Secondary category | Education                                      |
| Content rights     | Contains no third-party content                |
| Age rating         | 4+ (answer None or No to every question)       |
| Copyright          | 2026 Ari Metsähalme                            |
| Release            | Manually after approval                        |
| Support URL        | https://arime.github.io/klikki/support.html |
| Marketing URL      | https://arime.github.io/klikki/             |
| Privacy policy URL | https://arime.github.io/klikki/privacy.html |

## Promotional text (170)

A precise metronome app for iPhone, with song library, setlists and backing tracks.

## Keywords (100)

bpm,tempo,click,beat,tap,rhythm,practice,drum,guitar,bass,piano,band,gig,time signature,stage,song

## Description (4000)

Set a tempo and a time signature, choose which beats are accented, and press Start. Every beat is a click, a flash on screen and a tap you can feel, all on the same instant. Everything can be changed while it plays.

Save songs, put them in setlists and play a setlist on stage as large tiles. Give a song a backing track and it plays locked to the click.

PRECISE
Clicks run on the phone's audio clock, so the beat stays steady from 30 to 270 BPM.

QUICK TO SET
• Turn the knob, nudge with − and +, tap the tempo in, or type it
• Eight time signatures: 2/4, 3/4, 4/4, 5/4, 6/8, 7/8, 9/8 and 12/8
• Any combination of accented beats
• The time and the bars played, with a Reset

FEEL THE BEAT
Haptics on every beat, so you can keep time even when you can't hear the click. The Sound button silences the click while the light and the haptics carry on. Seven click sounds, all synthesised in code: Digital, Soft beep, Woodblock, Mallet, Glass, Tick and Pendulum.

SONGS AND SETLISTS
Save each song's tempo, time signature and accents, in a library you can search and sort. Put songs in setlists and step through the gig with Previous and Next beside the Start button.

BACKING TRACKS
Give a song an audio file and it plays locked to the click, after a count-in. Tap along in Sync mode to line them up and set the mix. With no song loaded, play a track on its own. One switch turns backing tracks off.

STAGE MODE
A setlist as large tiles. One tap starts a song, another stops it, and nothing else can be changed by mistake.

PRIVATE
No account, no ads, no tracking. The app collects no data. Optional iCloud sync keeps your songs and setlists the same on all your devices; backing track files stay on the device.

The click plays even when your phone is on silent. Set the volume with the phone's volume buttons. The screen stays on while playing and in stage mode, or whenever the app is open if you like.

## App privacy

Data collection: **Data Not Collected.** Songs and setlists synced through iCloud go to the user's own iCloud account and are not available to the developer, so they do not count as collected. Backing track files are copied into the app's storage on the device and never leave it.

## Pricing and availability

- Price: USD 0.00, free in every country.
- Availability: all countries and regions except the 27 EU member states, so that the app needs no EU trader status under the Digital Services Act, which would publish the developer's address and phone number. Norway, Iceland and Liechtenstein stay available.
- Not available in: AUT, BEL, BGR, HRV, CYP, CZE, DNK, EST, FIN, FRA, DEU, GRC, HUN, IRL, ITA, LVA, LTU, LUX, MLT, NLD, POL, PRT, ROU, SVK, SVN, ESP, SWE
- iPad: the app is iPhone only. iPads run it in iPhone compatibility mode; App Review may test it there.
- Apple silicon Macs: not available. The API cannot set this: in Pricing and Availability, under iPhone and iPad Apps on Apple Silicon Mac, untick "Make this app available" and click Save. It can be switched on later without a new build.

## App Review notes

1. Screen recording: attached to this submission, recorded on an iPhone with the latest iOS. It starts at launch and shows the typical flow: setting the tempo, starting and stopping, the rhythm sheet with the time signature and accents, saving a song, a setlist with Previous and Next, a backing track with its count-in and Sync mode, stage mode, and Settings. The app has no accounts, no user-generated content and no paid content; the app is free.

2. Purpose and audience: Klikki is a metronome for musicians, such as drummers, guitarists, pianists, bands and music students. It keeps a steady beat for practice, rehearsal and the stage. Every beat is a click, a flash on screen and a haptic tap, so the beat can be followed even when it cannot be heard. Songs store a tempo, time signature and accents under a name, setlists put songs in order for a gig, and stage mode shows a setlist as large tiles, so the right tempo is one tap away. A song can have a backing track, an audio file chosen by the user that plays in time with the click.

3. How to use it: no sign-in or setup is needed. The metronome is ready at launch.
- Tempo: turn the dial, tap − or +, tap Tap in time, or tap the number to type a tempo.
- Start and Stop: the large button at the bottom.
- Time signature and accents: tap the time signature, for example 4/4, next to Tap. The Rhythm sheet that opens has the eight signatures and a tile per beat; tap a tile to accent it or not.
- Songs and setlists: tap the title at the top to open the library. New song saves the current settings under a name; the Setlists tab makes setlists and adds songs to them. A song loaded from a setlist shows Previous and Next beside Start.
- Stage mode: open a setlist in the library and choose Stage mode. Tap a tile to start that song and tap it again to stop.
- Backing tracks: select Backing track at the top of the panel at the bottom of the screen, tap Choose file and pick any audio file from Files, for example an m4a, mp3 or wav. Start plays a count-in, then the track with the click. Sync opens Sync mode, where tapping along sets the tempo and the first beat, and a slider sets the mix.
- Settings: the ⋯ button at the top right opens a menu with Settings, which holds the click sound, haptic feedback, Keep screen awake and optional iCloud sync, which is off by default and needs a device signed in to iCloud.

4. External services: none, apart from Apple's iCloud key-value storage, used only for the optional sync of songs and setlists between the user's own devices. No third-party services, analytics, advertising, payment or AI services. All click sounds are generated in code. Backing track files are picked by the user with the system Files picker, copied into the app's own storage on the device and never uploaded or synced.

5. Regions: the app works the same in all regions and has no regional features or content.

6. The app is not in a regulated industry and contains no third-party material.

The click plays while the ring/silent switch is on silent, by design, so a musician hears it in any case.

## Screenshots

Required: 6.9" iPhone display (1320 × 2868 or 1290 × 2796). Smaller sizes are scaled from these.

`scripts/screenshots.sh` makes them in `screenshots/`, at 1320 × 2868, numbered in the order to upload:

1. The metronome with a 7/8 song at 168 BPM loaded, ready to start
2. A song with its backing track, stopped part-way through, with the track's progress and transport controls
3. Sync mode, with Tap tempo and Tap on beat 1, the offset, the count-in and the mix
4. The song library
5. A setlist of eight songs in order
6. Stage mode, with a setlist's songs as tiles and one playing
7. The rhythm sheet, with the time signatures and the accents
8. Settings, with the seven click sounds

`scripts/appstore.sh push` uploads them, in this order, to the 6.9" iPhone slot.
