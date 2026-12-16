// Optional cross-check of the exact hit-test fixtures against an independent
// implementation: Chromium's SVGGeometryElement.isPointInFill, top-most region
// first. Not part of CI (it needs Playwright and a Chromium build).
//
// Usage (from the repo root, with Playwright available):
//   node tools/content-pipeline/scripts/check-hittest-with-chromium.cjs \
//     content/illustrations/dinosaur_001/dinosaur_001.svg spec/fixtures/hittest/dinosaur_001.json \
//     content/illustrations/stress_001/stress_001.svg spec/fixtures/hittest/stress_001.json
const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage();
  let bad = 0;
  for (const [svgFile, fx] of [[process.argv[2], process.argv[3]], [process.argv[4], process.argv[5]]]) {
    await p.setContent(fs.readFileSync(svgFile, 'utf8'));
    const cases = JSON.parse(fs.readFileSync(fx, 'utf8')).cases;
    const results = await p.evaluate((cases) => {
      const svg = document.querySelector('svg');
      const regions = [...document.querySelectorAll('#regions > path')].reverse();
      return cases.map((c) => {
        const pt = svg.createSVGPoint(); pt.x = c.point[0]; pt.y = c.point[1];
        const hit = regions.find((r) => r.isPointInFill(pt));
        return { id: c.id, expected: c.expected, got: hit ? hit.id : null };
      });
    }, cases);
    for (const r of results) if (r.expected !== r.got) { bad++; console.log('MISMATCH', r); }
    console.log(svgFile.split('/').pop(), results.length, 'cases checked');
  }
  await b.close();
  process.exit(bad ? 1 : 0);
})();
