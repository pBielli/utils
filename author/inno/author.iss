; pBielli author tag for Inno Setup 6 installers (ASCII only: Inno reads includes in the system code page).
; Usage, in the app's .iss (before [Setup]):   #include "author\author.iss"
; then inside [Setup]:
;   AppPublisher={#AuthorName}
;   AppPublisherURL={#AuthorUrl}
;   AppSupportURL={#AuthorGithub}
;   AppContact={#AuthorContact}
;   AppComments=<app description> - {#AuthorLine}
;   AppCopyright={#AuthorCopyright}
;   VersionInfoCompany={#AuthorName}
;   VersionInfoCopyright={#AuthorCopyright}
;   WizardSmallImageFile={#AuthorSmallImages}
; Files: copy this folder next to the .iss as "author\" (the build script downloads it from
; https://raw.githubusercontent.com/pBielli/utils/main/author/inno/).
; Keep in step with ../author.json (same name, year, links).
#define AuthorName "pBielli"
#define AuthorFullName "Patrizio Bielli"
#define AuthorYear "2026"
#define AuthorUrl "https://pbielli.com"
#define AuthorGithub "https://github.com/pBielli"
#define AuthorContact "github.com/pBielli"
#define AuthorCopyright "(c) " + AuthorYear + " pBielli - pbielli.com - github.com/pBielli"
#define AuthorSmallImages "author\pbielli-small-55.bmp,author\pbielli-small-110.bmp"
; Text for the welcome page, e.g. WelcomeLabel2=...%n%n{#AuthorLine}
#define AuthorLine "by " + AuthorName + " - " + AuthorUrl + " - github.com/pBielli"
