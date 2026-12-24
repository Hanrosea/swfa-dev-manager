import writeExcelFile, { type Row } from "write-excel-file/browser";
import { firmwareStages } from "./schedule";
import { effortLabels, type Development } from "./types";

const sheet = "FW 개발내역 및 공수";
const effortKeys = ["management", "design", "development", "quality", "deployment", "execution"] as const;
type Column = [label: string, width: number];
const columns: Column[] = [
  ["개발코드", 20], ["개발명", 48], ["순번", 8], ["FW 지역", 20], ["FW구분", 16], ["FW 버전", 18], ["진행사항", 14],
  ...firmwareStages.flatMap((stage): Column[] => [[stage.label + " 시작일", 16], [stage.label + " 종료일", 16]]),
  ...effortKeys.map((key): Column => [effortLabels[key] + "(공수)", 21]),
];

function excelDate(value?: string) {
  return value ? { type: Date, value: new Date(value + "T00:00:00Z"), format: "yyyy-mm-dd" } : null;
}

export async function exportSchedule(items: Development[]) {
  const header: Row = columns.map(([label]) => ({
    value: label, fontWeight: "bold", textColor: "#FFFFFF", backgroundColor: "#304A6B",
  }));
  const data: Row[] = [header];
  for (const item of items) {
    // Keep projects without FW and count project-level effort only once.
    for (let index = 0; index < Math.max(1, item.firmware.length); index++) {
      const fw = item.firmware[index];
      data.push([
        item.code, { value: item.name, wrap: true }, fw ? index + 1 : null,
        fw?.region ?? null, fw?.kind ?? null, fw?.version ?? null, fw?.status ?? null,
        ...firmwareStages.flatMap(stage => [excelDate(fw?.[stage.start]), excelDate(fw?.[stage.end])]),
        ...effortKeys.map(key => index === 0 ? { value: item.effort[key], format: "#,##0.00" } : null),
      ]);
    }
  }
  await writeExcelFile([{
    sheet, data, columns: columns.map(([, width]) => ({ width })), stickyRowsCount: 1, stickyColumnsCount: 2,
  }]).toFile(sheet + ".xlsx");
}
