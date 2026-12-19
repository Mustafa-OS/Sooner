# Sooner

An iPhone app that shows where in England you could get NHS treatment sooner. In England you have a legal right to choose where you're referred for planned care, and every hospital's waiting times are published, but almost nobody uses either. Point your phone at your referral letter and Sooner shows which hospitals near you treat that specialty, how long their queues really are, and what to say to your GP.

Swift · SwiftUI · Vision OCR · NHS England open data

<p>
  <img src="docs/shots/map-england.png" width="250">
  <img src="docs/shots/map-local.png" width="250">
  <img src="docs/shots/phone-detail.png" width="250">
</p>

## What's different

Other waiting-time tools give one average per hospital. NHS England publishes more than that: for every hospital and specialty, how many people have been waiting 0 to 1 weeks, 1 to 2 weeks, and so on past a year. Sooner keeps that full picture and shows the shape of each queue.

That shape matters. For dermatology in London in September 2026, DMC Healthcare had a median wait of 2.8 weeks. Whittington Health had 25.1 weeks, and a large group of patients had been stuck at 25 to 40 weeks. An average alone wouldn't tell you about that group.

## The data

- NHS England Referral to Treatment waiting times, September 2026: 183,347 rows covering 478 providers, 2,783 services and 23 specialties.
- I checked my numbers against NHS England's own national figures before trusting them. My median wait came out at 12.2 weeks against their 12.2, and my share seen within 18 weeks at 65.8% against their 65.9%.
- Each hospital is coloured by the share of patients seen within 18 weeks, against the NHS standard of 92%. Only 10.6% of services in England meet it.
- The data, a map of England drawn from Natural Earth outlines and all 2,728 postcode districts fit in 1.3 MB inside the app, so it works with no signal at all.

## Other details

- It reads the referral letter with on-device text recognition and picks out the hospital, the specialty and any wait the letter quotes, so you can see the letter's number next to the published one.
- It adapts to the folding iPhone Duo. Shut, it shows one comparison. Open, it shows the comparison next to the list.

<img src="docs/shots/wide-layout.png" width="560">

## Limits

I tested the letter reader on a rendered letter, but the live camera hasn't been tried on a real device yet. The Adapty paywall is left out of this build. Distances are straight lines between the centres of postcode districts, which are typically about 0.6 km from your actual address.

## Run it

```bash
brew install xcodegen
xcodegen generate && open Sooner.xcodeproj
```

---

<sub>Built by <b>Mustafa Suleman</b>, MEng Design Engineering, Imperial College London · <a href="https://github.com/Mustafa-OS">More projects</a> · <a href="https://www.linkedin.com/in/mustafaosuleman/">LinkedIn</a></sub>
