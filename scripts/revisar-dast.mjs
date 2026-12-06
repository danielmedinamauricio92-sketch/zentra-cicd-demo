import { readFileSync } from "node:fs";

const report = JSON.parse(readFileSync(process.argv[2], "utf8"));
if (!Array.isArray(report.site) || report.site.length === 0) {
  throw new Error("ZAP no informó ningún sitio analizado");
}
let high = 0;
for (const site of report.site) {
  for (const alert of site.alerts ?? []) {
    console.log(`${alert.pluginid}: ${alert.name} (${alert.riskdesc})`);
    if (Number(alert.riskcode) >= 3) high++;
  }
}
if (high) throw new Error(`DAST encontró ${high} alertas de riesgo alto`);
console.log("Sin alertas de riesgo alto. Revisar también las advertencias del informe HTML.");
