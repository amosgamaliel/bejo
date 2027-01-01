import "reflect-metadata";
import { NestFactory } from "@nestjs/core";
import {
  Catch,
  Module,
  Controller,
  Get,
  Post,
  Body,
  Req,
  Res,
  Param,
  Query,
  ForbiddenException,
  UnauthorizedException,
  ConflictException,
  UseInterceptors,
  UploadedFile,
} from "@nestjs/common";
import { FileInterceptor } from "@nestjs/platform-express";
import {
  SwaggerModule,
  DocumentBuilder,
  ApiBearerAuth,
  ApiBody,
} from "@nestjs/swagger";
import { PrismaClient } from "@prisma/client";
import {
  randomUUID,
  randomBytes,
  scryptSync,
  timingSafeEqual,
  createHash,
} from "node:crypto";
import {
  InvalidInput,
  check,
  str,
  date,
  num,
  vehicle,
  closing,
  publicEntry,
  states,
} from "./domain";
import { notify, upload, download, report, dashboard } from "./services";
const db = new PrismaClient(),
  env = process.env;
const digest = (s: string) => createHash("sha256").update(s).digest("hex");
function password(s: string, salt = randomBytes(16).toString("hex")) {
  check(
    str(s).length >= 10 && s.length <= 128,
    "Kata sandi minimal 10 karakter",
  );
  return salt + ":" + scryptSync(s, salt, 64).toString("hex");
}
const kinds = ["branches", "users", "menus", "vehicles", "closings"];
const owner = (u) => u.data.role === "owner";
function allow(cond: any) {
  if (!cond) throw new ForbiddenException("Akses ditolak");
}
const today = (zone) =>
  new Intl.DateTimeFormat("sv-SE", { timeZone: zone }).format(new Date());
async function user(req: any) {
  const token = digest(
    (req.headers.authorization || "").replace(/^Bearer /, ""),
  );
  const s = await db.session.findUnique({ where: { token } });
  if (!s || s.expires < new Date())
    throw new UnauthorizedException("Silakan masuk kembali");
  const u = await db.entry.findUnique({ where: { id: s.userId } });
  if (!u || !(u.data as any).active) throw new UnauthorizedException();
  return { ...u, data: u.data as any, token };
}
async function seed() {
  if (await db.entry.count()) return;
  const entry = (id, kind, branch, data) => ({
    id,
    kind,
    branch,
    date: "2000-01-01",
    version: 1,
    data,
  });
  const list = [
    entry("users:owner", "users", "", {
      name: "Owner",
      role: "owner",
      active: true,
      hash: password(env.OWNER_PASSWORD || ""),
    }),
  ];
  for (const [id, type, name] of [
    ["mobil", "vehicles", "Bejo Mobilindo"],
    ["ayam", "closings", "Warung Ayam"],
  ]) {
    const b = "branches:" + id;
    list.push(entry(b, "branches", b, { type, name, zone: "Asia/Jakarta" }));
    if (env.DEMO_PASSWORD)
      list.push(
        entry("users:" + id, "users", b, {
          name: id,
          role: "staff",
          active: true,
          hash: password(env.DEMO_PASSWORD),
        }),
      );
  }
  for (const [
    i,
    name,
  ] of "Ayam,Bebek,Lele,Nila,Ati ampela,Sate usus,Sate kulit,Tahu,Tempe,Nasi,Terong,Kangkung,Pete,Telur"
    .split(",")
    .entries()) {
    const unit = [
      "potong",
      "potong",
      "ekor",
      "ekor",
      "tusuk",
      "tusuk",
      "tusuk",
      "potong",
      "potong",
      "liter",
      "kg",
      "ikat",
      "buah",
      "biji",
    ][i];
    list.push(
      entry("menus:" + i, "menus", "branches:ayam", {
        name,
        unit,
        salesUnit: [9, 10, 11].includes(i) ? "porsi" : unit,
        history: [],
      }),
    );
  }
  await db.entry.createMany({ data: list });
}
const attempts = new Map<string, number[]>();
@ApiBearerAuth()
@Controller()
class Api {
  @Post("auth/login")
  @ApiBody({ schema: { example: { login: "owner", password: "..." } } })
  async login(@Req() req, @Body() b) {
    const id = "users:" + str(b.login).toLowerCase();
    const key = req.ip,
      recent = (attempts.get(key) || []).filter((t) => t > Date.now() - 60000);
    allow(recent.length < 20);
    attempts.set(key, [...recent, Date.now()]);
    const u: any = await db.entry.findUnique({ where: { id } }),
      h = u?.data.hash;
    if (
      !u?.data.active ||
      !h ||
      !timingSafeEqual(
        Buffer.from(h),
        Buffer.from(password(b.password, h.split(":")[0])),
      )
    )
      throw new UnauthorizedException("Login gagal");
    const token = randomBytes(32).toString("hex");
    await db.session.create({
      data: {
        token: digest(token),
        userId: id,
        expires: new Date(Date.now() + 7 * 86400000),
      },
    });
    return {
      token,
      id,
      branch: u.branch,
      name: u.data.name,
      role: u.data.role,
    };
  }
  @Post("auth/logout") async logout(@Req() r) {
    const u = await user(r);
    await db.session.delete({ where: { token: u.token } });
    return { ok: true };
  }
  @Post("auth/push") async push(@Req() r, @Body() b) {
    const u = await user(r);
    allow(owner(u));
    await db.session.update({
      where: { token: u.token },
      data: { push: str(b.token) },
    });
    return { ok: true };
  }
  @Get("dashboard") async board(@Req() r, @Query() q) {
    const u = await user(r);
    allow(owner(u));
    return dashboard(
      await db.entry.findMany({
        where: { kind: { in: ["closings", "vehicles", "branches"] } },
      }),
      q,
    );
  }
  @Get("reports/audit") async audit(@Req() r, @Query("id") id) {
    allow(owner(await user(r)));
    return db.change.findMany({
      where: id ? { entry: id } : {},
      orderBy: { at: "desc" },
      take: id ? undefined : 100,
    });
  }
  @Get("reports/:format") async export(
    @Req() r,
    @Query() q,
    @Param("format") fmt,
    @Res() res,
  ) {
    const data = await this.board(r, q);
    await report(data, fmt, res);
  }
  @Post("attachments/:branch")
  @UseInterceptors(FileInterceptor("file", { limits: { fileSize: 8000000 } }))
  async file(@Req() r, @Param("branch") branch, @UploadedFile() file) {
    const u = await user(r);
    allow(owner(u) || u.branch === branch);
    const id = randomUUID();
    check(
      file &&
        ["image/jpeg", "image/png", "application/pdf"].includes(file.mimetype),
    );
    await upload(id, file);
    await db.attachment.create({
      data: { id, branch, actor: u.id, mime: file.mimetype },
    });
    return { id };
  }
  @Get("attachments/:id") async open(@Req() r, @Param("id") id) {
    const u = await user(r),
      a = await db.attachment.findUnique({ where: { id } });
    allow(a && (owner(u) || a.branch === u.branch));
    return { url: await download(id) };
  }
  @Get("imports/majoo") async imports(@Req() r) {
    await user(r);
    return {
      enabled: false,
      fields: ["date", "branch", "items", "payments", "discount", "fee"],
      message: "Menunggu contoh PDF Majoo",
    };
  }
  @Get(":kind") async list(@Req() r, @Param("kind") kind) {
    const u = await user(r);
    allow(kinds.includes(kind) && (owner(u) || kind !== "users"));
    return (
      await db.entry.findMany({
        where: { kind, ...(owner(u) ? {} : { branch: u.branch }) },
        orderBy: { date: "desc" },
      })
    ).map((e) => publicEntry(e, owner(u)));
  }
  @Post(":kind")
  @ApiBody({
    schema: {
      example: {
        key: "uuid",
        branch: "branches:ayam",
        date: "2026-12-23",
        version: 0,
        data: {},
      },
    },
  })
  async save(@Req() r, @Param("kind") kind, @Body() b) {
    const u = await user(r),
      admin = owner(u);
    allow(
      kinds.includes(kind) &&
        (admin || ["vehicles", "closings"].includes(kind)),
    );
    const key = u.id + "/" + str(b.key),
      day = date(b.date),
      d = b.data;
    check(d && typeof d === "object" && !Array.isArray(d));
    const branch =
      kind === "branches" ? b.id || "branches:" + randomUUID() : str(b.branch);
    allow(admin || branch === u.branch);
    const id =
      kind === "branches"
        ? branch
        : kind === "closings"
          ? "closings:" + branch + ":" + day
          : kind === "users"
            ? "users:" + str(d.login).toLowerCase()
            : b.id || kind + ":" + randomUUID();
    check(id.startsWith(kind + ":"));
    try {
      const saved = await db.$transaction(
        async (tx) => {
          const prior = await tx.change.findUnique({ where: { key } });
          if (prior) {
            const current = await tx.entry.findUnique({
              where: { id: prior.entry },
            });
            allow(
              current &&
                current.kind === kind &&
                (admin || current.branch === u.branch),
            );
            return { e: current, replay: true };
          }
          const old: any = await tx.entry.findUnique({ where: { id } });
          if (
            (old?.version || 0) !== b.version ||
            (old && old.branch !== branch)
          )
            throw new ConflictException(
              "Data berubah atau sudah tercatat. Muat ulang.",
            );
          if (old && !admin) allow(kind === "vehicles");
          if (old && admin) str(b.reason);
          const br: any = await tx.entry.findUnique({ where: { id: branch } });
          if (kind !== "branches") {
            check(br?.kind === "branches");
            if (kind !== "users")
              check(
                br.data.type === (kind === "menus" ? "closings" : kind),
                "Cabang tidak sesuai",
              );
          }
          let data: any;
          if (kind === "branches") {
            check(
              ["vehicles", "closings"].includes(d.type) &&
                (!old || d.type === old.data.type),
            );
            check(
              ["Asia/Jakarta", "Asia/Makassar", "Asia/Jayapura"].includes(
                d.zone,
              ),
              "Zona waktu tidak valid",
            );
            data = { name: str(d.name), type: d.type, zone: d.zone };
          } else if (kind === "users") {
            check(/^[a-z0-9_.-]{2,48}$/.test(d.login) && d.login !== "owner");
            data = {
              name: str(d.name),
              role: "staff",
              active: d.active === true,
              hash: d.password ? password(d.password) : old?.data.hash,
            };
            check(data.hash, "Isi kata sandi");
            await tx.session.deleteMany({ where: { userId: id } });
          } else if (kind === "menus") {
            const history = (old?.data.history || []).filter(
              (h) => h.date !== day,
            );
            history.push({
              date: day,
              price: num(d.price),
              hpp: d.hpp == null ? null : num(d.hpp),
            });
            data = {
              name: str(d.name),
              unit: str(d.unit),
              salesUnit: str(d.salesUnit),
              history,
            };
          } else {
            const now = today(br.data.zone);
            check(day <= now, "Tanggal belum tiba");
            for (const a of [
              d.file,
              ...(d.expenses || []).map((x) => x.file),
            ].filter(Boolean))
              check(
                (await tx.attachment.findUnique({ where: { id: a } }))
                  ?.branch === branch,
                "Lampiran tidak valid",
              );
            if (kind === "closings") {
              data = closing(
                d,
                await tx.entry.findMany({ where: { branch, kind: "menus" } }),
                day,
                b.refreshCost === true && admin ? null : old,
              );
            } else {
              data = vehicle(d, day);
              check(
                data.ledger.every((l) => l.date <= now) &&
                  (!data.result.revenue || data.saleDate <= now),
              );
              if (!admin) {
                if (!old) check(d.status === "Pembelian");
                else {
                  const prev = old.data;
                  allow(
                    day === old.date &&
                      prev.status !== "Terjual" &&
                      [0, 1].includes(
                        states.indexOf(d.status) - states.indexOf(prev.status),
                      ),
                  );
                  for (const f of [
                    "brand",
                    "model",
                    "plate",
                    "type",
                    "year",
                    "km",
                    "color",
                    "seller",
                    "buy",
                    "broker",
                    "travel",
                    "extra",
                  ])
                    allow(d[f] === prev[f]);
                  for (const [i, l] of prev.ledger.entries())
                    for (const f of ["kind", "date", "name", "amount"])
                      allow(l[f] === data.ledger[i]?.[f]);
                }
                if (d.status === "Terjual")
                  check(
                    data.result.balance === 0,
                    "Kembalikan sisa deposit sebelum penjualan",
                  );
              }
            }
          }
          const e = {
            id,
            branch,
            kind,
            data,
            date: day,
            version: b.version + 1,
          };
          if (old) {
            const changed = await tx.entry.updateMany({
              where: { id, version: b.version },
              data: e,
            });
            if (!changed.count) throw new ConflictException();
          } else await tx.entry.create({ data: e });
          await tx.change.create({
            data: {
              key,
              actor: u.id,
              entry: id,
              version: e.version,
              reason: b.reason || (old ? "Perkembangan kendaraan" : "Baru"),
              snapshot: publicEntry(e, true),
            },
          });
          return { e, replay: false };
        },
        { isolationLevel: "Serializable" },
      );
      if (!saved.replay && ["closings", "vehicles"].includes(kind))
        void notify(db, saved.e).catch(() =>
          console.warn("Pengiriman notifikasi gagal"),
        );
      return publicEntry(saved.e, admin);
    } catch (e) {
      if (["P2002", "P2034"].includes(e.code))
        throw new ConflictException("Konflik transaksi. Muat ulang.");
      throw e;
    }
  }
}
@Catch(InvalidInput)
class Validation {
  catch(e: InvalidInput, h) {
    h.switchToHttp().getResponse().status(400).json({ message: e.message });
  }
}
@Module({ controllers: [Api] })
class App {}
async function start() {
  await seed();
  const app = await NestFactory.create(App);
  app.useGlobalFilters(new Validation());
  app.setGlobalPrefix("v1");
  if (env.WEB_ORIGIN) app.enableCors({ origin: env.WEB_ORIGIN });
  SwaggerModule.setup(
    "docs",
    app,
    SwaggerModule.createDocument(
      app,
      new DocumentBuilder()
        .setTitle("Bejo")
        .setVersion("1")
        .addBearerAuth()
        .build(),
    ),
  );
  await app.listen(+env.PORT || 3000, env.HOST || "127.0.0.1");
}
start();
