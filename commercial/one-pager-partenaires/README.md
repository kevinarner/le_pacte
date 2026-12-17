# One pager « Swend partenaires »

Fiche d'une page A4 pour relancer les restaurants déjà contactés : le concept,
ce que le restaurant y gagne, la collaboration (commission de 15 %, 10 € versés
en cas d'annulation le jour J, geste offert facultatif), un exemple de revenus
et les étapes pour nous rejoindre.

- `swend-partenaires.html` : source, dans le style de l'app (crème, bordeaux,
  écriture manuscrite Caveat). Logo et symbole intégrés en base64.
- `swend-partenaires.pdf` : impression A4 d'une page, générée depuis le HTML.

## Numéros de téléphone

Le dépôt est public : les numéros de Kevin et d'Eliot sont masqués
(`06 •• •• •• ••`) dans ces deux fichiers. La version diffusée aux restaurants
contient les vrais numéros ; pour la régénérer, remplacer les deux lignes
`<a class="tel">06 •• •• •• ••</a>` par les numéros (avec un lien `tel:`),
sans committer le résultat.

## Régénérer le PDF

Avec Chromium et Playwright (format A4, fonds imprimés) :

```js
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage();
  await p.goto('file://' + process.argv[2]);
  await p.waitForTimeout(500);
  await p.pdf({ path: process.argv[3], format: 'A4', printBackground: true });
  await b.close();
})();
```

Le bloc `@media print` règle le zoom (`.sheet{zoom:.76}`) pour tenir sur une
page. À l'impression, l'encart « Fin janvier » a une ombre nette plutôt que
floue : une ombre floue devient une image grise que certains lecteurs PDF
affichent en carré gris.
