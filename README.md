# Nihongo a puntate

App in italiano per imparare il giapponese da principianti, con anime e manga.

- **Guarda**: una finestrella sopra Netflix o Telegram legge i sottotitoli **giapponesi** a schermo e mostra furigana, traduzione italiana e parole che non sai ancora. In pausa spiega la battuta parola per parola, con le regole.
- **Studia**: analisi delle frasi, ripasso a intervalli, 50 regole, kana e progressi.

Il testo dello schermo viene letto e tradotto sull'iPad: nessuna immagine viene salvata o inviata.

## Struttura

- `web/`: parte di studio, parole, regole, aspetto e comportamento della finestrella (`live.js`)
- `ios/`: app nativa (iPadOS 18 o successivo), generata con XcodeGen da `ios/project.yml`
- `test/`: prove della parte web, con `node test/core.test.js` e `node test/live.test.js`

## Aggiornamenti

- **`web/`**: dopo ogni modifica esegui `node tools/versione.js`. Al push su `main`, `contenuti.yml` esegue le prove e pubblica i file nel ramo `contenuti`; l'app li scarica quando viene aperta. Se una versione non parte, l'app torna a quella inclusa.
- **`ios/`**: `ipad.yml` compila l'app, la prova sul simulatore e aggiorna la pagina Releases. L'app va reinstallata.

Per installare: scarica `Nihongo.ipa` dalla pagina Releases e installala con Sideloadly. Con un Apple ID gratuito va rinnovata ogni 7 giorni.

## Limiti noti

- Servono sottotitoli in giapponese visibili sullo schermo.
- Se un'app oscura anche i sottotitoli durante la cattura dello schermo, la finestrella non può leggerli.
- Traduzioni e spiegazioni non sono state riviste da un madrelingua.

Elenco di base delle parole: [open-anki-jlpt-decks](https://github.com/jamsinclair/open-anki-jlpt-decks), licenza MIT (vedi `web/LICENZA-PAROLE.txt`).
