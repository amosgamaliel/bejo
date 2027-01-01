import {
  S3Client,
  PutObjectCommand,
  GetObjectCommand,
} from "@aws-sdk/client-s3";
import { getSignedUrl } from "@aws-sdk/s3-request-presigner";
import { getApps, initializeApp } from "firebase-admin/app";
import { getMessaging } from "firebase-admin/messaging";
import PDFDocument from "pdfkit";
import Excel from "exceljs";
import { check, date, sum } from "./domain";
const env = process.env;
const s3 = new S3Client({
  endpoint: env.S3_ENDPOINT || undefined,
  region: env.AWS_REGION || "ap-southeast-1",
  forcePathStyle: true,
});
export async function upload(id, file) {
  check(env.S3_BUCKET, "Penyimpanan lampiran belum aktif");
  await s3.send(
    new PutObjectCommand({
      Bucket: env.S3_BUCKET,
      Key: id,
      Body: file.buffer,
      ContentType: file.mimetype,
    }),
  );
}
export function download(id) {
  return getSignedUrl(
    s3,
    new GetObjectCommand({
      Bucket: env.S3_BUCKET,
      Key: id,
      ResponseContentDisposition: "attachment",
    }),
    { expiresIn: 120 },
  );
}
export async function notify(db, e) {
  if (!env.GOOGLE_APPLICATION_CREDENTIALS) return;
  const title =
    e.kind === "closings"
      ? e.data.result.warnings.length
        ? "Laporan dengan selisih"
        : "Laporan masuk"
      : e.data.status === "Terjual"
        ? "Mobil terjual"
        : "Pembaruan kendaraan";
  if (!getApps().length) initializeApp();
  const sessions = await db.session.findMany({
    where: {
      userId: "users:owner",
      expires: { gt: new Date() },
      push: { not: null },
    },
  });
  for (const token of new Set<string>(sessions.map((s) => s.push)))
    await getMessaging().send({
      token,
      notification: { title, body: e.date + " • " + e.branch },
    });
}
export { dashboard } from "./domain";
export async function report(d, fmt, res) {
  check(["pdf", "xlsx"].includes(fmt));
  const rows = [
    ["Tanggal", "Cabang", "Transaksi", "Omzet (Rp)", "Estimasi laba (Rp)"],
    ...d.data.map((x) => [
      x.date,
      x.name,
      x.ref,
      x.revenue,
      x.profit ?? "Belum lengkap",
    ]),
    ["Total", "", "", d.revenue, d.profit ?? "Belum lengkap"],
  ];
  const title = "Bejo   /   " + d.from + "  -  " + d.to;
  res.attachment("Bejo-" + d.to + "." + fmt);
  if (fmt === "xlsx") {
    const book = new Excel.Workbook(),
      sheet = book.addWorksheet("Rekap");
    sheet.addRow([title]);
    sheet.addRows(rows);
    sheet.columns.forEach((c) => (c.width = 26));
    sheet.getRow(2).font = { bold: true };
    await book.xlsx.write(res);
    res.end();
  } else {
    const doc = new PDFDocument({ margin: 36 });
    doc.pipe(res);
    doc.fontSize(17).text(title);
    let y = 85;
    for (const row of rows) {
      if (y > 715) {
        doc.addPage();
        y = 45;
      }
      let h = 0;
      doc.fontSize(9);
      row.forEach((v, i) => {
        const t = typeof v === "number" ? v.toLocaleString("id-ID") : String(v);
        doc.text(t, 36 + i * 105, y, { width: 102 });
        h = Math.max(h, doc.heightOfString(t, { width: 102 }));
      });
      y += h + 9;
    }
    doc.end();
  }
}
