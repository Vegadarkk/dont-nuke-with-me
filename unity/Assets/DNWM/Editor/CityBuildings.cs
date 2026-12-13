// Every building of the city, placed on the Spark footprints. Names on the signs come from the Spark
// localisation (loc.*.d). Fronts face south unless noted (yaw 0 = front towards -z).
using System.Collections.Generic;
using System.Linq;
using UnityEngine;
using Random = System.Random;

namespace DNWM.EditorTools
{
    public static partial class CityBuilder
    {
        static Material Brick => Mats.PBR("red_brick", 3f, Color.white, 0.6f);
        static Material Brick2 => Mats.PBR("brick_wall_02", 3f, Color.white, 0.6f);
        static Material PaintedBrick(Color c) => Mats.PBR("painted_brick", 3f, c, 0.6f, 1f, "_" + ColorUtility.ToHtmlStringRGB(c));
        static Material Stone => Mats.PBR("concrete_wall_008", 4f, new Color(0.93f, 0.89f, 0.8f), 0.4f);
        static Material Panels(Color c) => Mats.PBR("concrete_panels", 6f, c, 0.45f, 1f, "_" + ColorUtility.ToHtmlStringRGB(c));
        static Material Block(Color c) => Mats.PBR("concrete_block_wall", 3f, c, 0.4f, 1f, "_" + ColorUtility.ToHtmlStringRGB(c));
        static Material Siding(Color c) => Mats.PBR("weathered_plank_siding", 2.5f, c, 0.35f, 1f, "_" + ColorUtility.ToHtmlStringRGB(c));

        static BuildingSpec S(string name, float cx, float zFront, float w, float d, int floors, Style st, Material wall, float yaw = 0)
        {
            return new BuildingSpec
            {
                Name = name, Pos = new Vector3(cx, CurbH, zFront), Yaw = yaw, W = w, D = d, Floors = floors, Style = st,
                WallMat = wall, Seed = name.GetHashCode()
            };
        }

        static GameObject B(BuildingSpec s) => Kit.Build(s, tTown);

        static void BuildBuildings()
        {
            // ---------------- north side of Main St (fronts on z = 13.75)
            var pine = S("Pine View Apartments", -37f, 13.75f, 12.5f, 12.8f, 3, Style.Commercial, Brick);
            pine.GroundH = 4f; pine.FloorH = 4f; pine.ShopFront = false; pine.DoorW = 1.6f;
            pine.Sign = "PINE VIEW APARTMENTS"; pine.SignBoard = new Color(0.12f, 0.2f, 0.16f); pine.SignText = new Color(0.95f, 0.9f, 0.75f);
            var pineGo = B(pine);
            Canopy(pineGo.transform, 0, 3.0f, 2.2f, 1.6f);

            var cloth = S("Tacoma Outfitters", -28.25f, 13.75f, 4.8f, 12f, 2, Style.Commercial, PaintedBrick(new Color(0.55f, 0.66f, 0.6f)));
            cloth.DoorX = 1.1f; cloth.DoorW = 1.1f; cloth.Sign = "TACOMA OUTFITTERS"; cloth.Awning = true;
            cloth.AwningColor = new Color(0.12f, 0.3f, 0.18f); cloth.SignBoard = new Color(0.1f, 0.18f, 0.12f);
            cloth.InteriorTint = new Color(0.85f, 0.8f, 0.7f);
            B(cloth);

            var pawn = S("Tacoma Pawn & Loan", -20f, 13.75f, 11.4f, 11.8f, 1, Style.Commercial, Brick2);
            pawn.GroundH = 5.2f; pawn.Sign = "PAWN & LOAN"; pawn.SignBoard = new Color(0.05f, 0.05f, 0.05f);
            pawn.SignText = new Color(1f, 0.82f, 0.15f); pawn.BarsOnWindows = true; pawn.InteriorTint = new Color(0.9f, 0.85f, 0.7f);
            B(pawn);

            var suds = S("Suds Laundromat", -11.4f, 13.75f, 5.6f, 12f, 2, Style.Commercial, PaintedBrick(new Color(0.62f, 0.72f, 0.8f)));
            suds.Sign = "SUDS"; suds.Awning = true; suds.AwningColor = new Color(0.15f, 0.3f, 0.55f); suds.InteriorTint = new Color(0.85f, 0.9f, 0.95f);
            B(suds);

            var police = S("Police Station", 18.05f, 13.75f, 19.1f, 25f, 2, Style.Civic, Panels(new Color(0.82f, 0.82f, 0.8f)));
            police.ShopFront = false; police.DoorX = 16f - 18.05f; police.DoorW = 2.2f; police.FloorH = 3.6f;
            police.Sign = "TACOMA POLICE  ·  SECTOR 3"; police.SignBoard = new Color(0.08f, 0.12f, 0.25f); police.SignText = Color.white;
            police.SideMat = Panels(new Color(0.75f, 0.75f, 0.74f));
            var policeGo = B(police);
            Canopy(policeGo.transform, police.DoorX, 3.6f, 3.2f, 2.4f);
            Flagpole(new Vector3(9.8f, CurbH, 12.6f));
            PoliceLot();

            var hosp = S("Puget Sound General", 36.5f, 13.75f, 15.5f, 16.6f, 4, Style.Civic, Panels(new Color(0.9f, 0.9f, 0.88f)));
            hosp.ShopFront = false; hosp.DoorX = 32.21f - 36.5f; hosp.DoorW = 2.4f; hosp.GroundH = 4.6f; hosp.FloorH = 3.6f;
            hosp.Sign = "EMERGENCY"; hosp.SignBoard = new Color(0.65f, 0.05f, 0.05f); hosp.SignText = Color.white;
            var hospGo = B(hosp);
            Canopy(hospGo.transform, hosp.DoorX, 3.8f, 4.5f, 3.6f);
            Kit.SignText(hospGo.transform, "PUGET SOUND GENERAL", new Vector3(0, hosp.TotalH + 1.1f, 0.4f), 0, 13f, 1.3f,
                new Color(0.15f, 0.35f, 0.6f), true);
            var hb = new MB();
            hb.Box(Mats.Paint("Hosp_SignFrame", new Color(0.92f, 0.92f, 0.9f)), new Vector3(0, hosp.TotalH + 1.1f, 0.55f), new Vector3(13.5f, 1.6f, 0.2f), 0, MB.F.All);
            hb.Build("Roof Sign Board", hospGo.transform);

            // ---------------- north-west block (Iron Ravens, smoke shop, Olympic Peninsula sign)
            var bar = S("Iron Ravens MC Bar", -81.8f, 13.75f, 12f, 10.5f, 1, Style.Commercial, PaintedBrick(new Color(0.2f, 0.2f, 0.21f)));
            bar.GroundH = 4.8f; bar.ShopFront = false; bar.BarsOnWindows = true; bar.Sign = "IRON RAVENS MC";
            bar.SignBoard = new Color(0.05f, 0.05f, 0.05f); bar.SignText = new Color(1f, 0.15f, 0.1f);
            B(bar);
            var smoke = S("Smoke & Lotto", -72.2f, 13.75f, 6f, 4.6f, 1, Style.Commercial, PaintedBrick(new Color(0.78f, 0.66f, 0.38f)));
            smoke.GroundH = 3.9f; smoke.DoorW = 1.1f; smoke.Sign = "SMOKE & LOTTO"; smoke.SignBoard = new Color(0.08f, 0.2f, 0.1f);
            smoke.SignText = new Color(0.4f, 1f, 0.45f); smoke.BarsOnWindows = true; smoke.RoofProps = false;
            B(smoke);
            OlympicSign();
            OrtegaLot();

            // ---------------- block between Main St and Dock St (fronts on z = -30.75, facing Dock St)
            var garage = S("Tacoma Auto Repair", -88f, -30.75f, 11.5f, 16.5f, 1, Style.Industrial, Block(new Color(0.85f, 0.84f, 0.8f)));
            garage.GroundH = 5.6f; garage.ShopFront = false; garage.DoorX = -4.75f; garage.DoorW = 1.0f;
            garage.GarageDoors = new[] { -0.9f, 3.3f }; garage.GarageW = 3.6f; garage.GarageH = 4.0f; garage.Cornice = false;
            garage.Sign = "TACOMA AUTO REPAIR"; garage.SignBoard = new Color(0.1f, 0.15f, 0.35f); garage.SignText = Color.white;
            B(garage);
            var bank = S("Puget Sound Savings", -76f, -30.75f, 12.5f, 14.1f, 2, Style.Civic, Stone);
            bank.ShopFront = false; bank.GroundH = 4.8f; bank.FloorH = 3.4f; bank.DoorW = 2.0f;
            bank.Sign = "PUGET SOUND SAVINGS"; bank.SignBoard = new Color(0.82f, 0.78f, 0.68f); bank.SignText = new Color(0.12f, 0.2f, 0.35f);
            bank.SignLit = false;
            var bankGo = B(bank);
            Portico(bankGo.transform, 0, 8.6f, 4.6f, 4);
            Atm(bankGo.transform, -80f - -76f);
            var guns = S("Narrows Firearms", -63f, -30.75f, 9.5f, 10.7f, 1, Style.Commercial, PaintedBrick(new Color(0.42f, 0.4f, 0.36f)));
            guns.GroundH = 4.8f; guns.BarsOnWindows = true; guns.Sign = "NARROWS FIREARMS";
            guns.SignBoard = new Color(0.15f, 0.12f, 0.1f); guns.SignText = new Color(0.95f, 0.85f, 0.6f);
            B(guns);
            var tires = S("Discount Tire & Brake", -98.2f, -30.75f, 6.3f, 14f, 1, Style.Industrial, Mats.Corrugated);
            tires.ShopFront = false; tires.GroundH = 5f; tires.GarageDoors = new[] { 0.6f }; tires.GarageW = 3.2f; tires.DoorX = -2.3f; tires.DoorW = 0.9f;
            tires.Sign = "TIRES"; tires.SignBoard = new Color(0.9f, 0.75f, 0.1f); tires.SignText = new Color(0.05f, 0.05f, 0.05f); tires.SignLit = false; tires.Cornice = false;
            B(tires);

            var market = S("Harborview Market", -33f, -30.75f, 16.5f, 15.8f, 1, Style.BigBox, PaintedBrick(new Color(0.88f, 0.84f, 0.74f)));
            market.GroundH = 6.6f; market.Sign = "HARBORVIEW MARKET"; market.SignBoard = new Color(0.1f, 0.35f, 0.2f);
            market.SignText = Color.white; market.InteriorTint = new Color(0.95f, 0.93f, 0.88f); market.DoorW = 2.4f;
            B(market);
            var pharm = S("Rainier Pharmacy", -16f, -30.75f, 11.8f, 11.3f, 1, Style.Commercial, PaintedBrick(new Color(0.92f, 0.92f, 0.9f)));
            pharm.GroundH = 5.0f; pharm.Sign = "RAINIER PHARMACY"; pharm.SignBoard = new Color(0.95f, 0.95f, 0.95f);
            pharm.SignText = new Color(0.8f, 0.08f, 0.1f); pharm.InteriorTint = new Color(0.95f, 0.97f, 1f);
            B(pharm);
            var hard = S("Sound Hardware", 16f, -30.75f, 15f, 15.75f, 1, Style.BigBox, Block(new Color(0.86f, 0.62f, 0.4f)));
            hard.GroundH = 6.2f; hard.Sign = "SOUND HARDWARE"; hard.SignBoard = new Color(0.85f, 0.35f, 0.05f);
            hard.SignText = Color.white; hard.InteriorTint = new Color(0.9f, 0.85f, 0.75f);
            B(hard);
            GardenCenter(new Vector3(23.6f, CurbH, -30.75f));
            var cafe = S("Harbor Cafe", 37.43f, -30.75f, 11.5f, 12.4f, 1, Style.Commercial, Siding(new Color(0.55f, 0.75f, 0.78f)));
            cafe.GroundH = 4.4f; cafe.Sign = "HARBOR CAFE"; cafe.Awning = true; cafe.AwningColor = new Color(0.1f, 0.18f, 0.35f);
            cafe.SignBoard = new Color(0.1f, 0.18f, 0.35f); cafe.SignText = new Color(1f, 0.95f, 0.85f); cafe.InteriorTint = new Color(1f, 0.88f, 0.7f);
            B(cafe);

            // ---------------- Lincoln District: shops north of S 38th (fronts on z = -66.75)
            const float lf = -66.75f;
            var quick = S("QuickStop 24", -95f, lf, 9f, 10f, 1, Style.Commercial, PaintedBrick(new Color(0.85f, 0.85f, 0.83f)));
            quick.GroundH = 4.4f; quick.Sign = "QUICKSTOP 24"; quick.SignBoard = new Color(0.75f, 0.08f, 0.08f); quick.SignText = Color.white;
            quick.InteriorTint = new Color(1f, 1f, 0.95f);
            B(quick);
            var asian = S("Golden Lotus Asian Market", -81f, lf, 11f, 11f, 2, Style.Commercial, PaintedBrick(new Color(0.75f, 0.3f, 0.25f)));
            asian.Sign = "GOLDEN LOTUS MARKET"; asian.SignBoard = new Color(0.6f, 0.05f, 0.05f); asian.SignText = new Color(1f, 0.85f, 0.3f);
            asian.Awning = true; asian.AwningColor = new Color(0.65f, 0.08f, 0.06f); asian.InteriorTint = new Color(1f, 0.92f, 0.8f);
            B(asian);
            var latino = S("Mercado La Esperanza", -67f, lf, 11f, 11f, 1, Style.Commercial, PaintedBrick(new Color(0.95f, 0.78f, 0.45f)));
            latino.GroundH = 4.8f; latino.Sign = "MERCADO LA ESPERANZA"; latino.SignBoard = new Color(0.1f, 0.4f, 0.2f);
            latino.SignText = Color.white; latino.Awning = true; latino.AwningColor = new Color(0.1f, 0.45f, 0.2f);
            B(latino);
            Filler("Lincoln Pho", -55f, lf, 10f, 12f, 2, PaintedBrick(new Color(0.85f, 0.75f, 0.55f)), "LINCOLN PHO", new Color(0.7f, 0.1f, 0.1f), true);
            Filler("Dollar Plus", -43.5f, lf, 11f, 12f, 1, Brick2, "DOLLAR PLUS", new Color(0.1f, 0.3f, 0.6f), false);
            Filler("Thai Basil", -32f, lf, 10f, 12f, 1, PaintedBrick(new Color(0.55f, 0.6f, 0.45f)), "THAI BASIL", new Color(0.15f, 0.35f, 0.15f), true);
            Filler("Salon Nova", -21.5f, lf, 8f, 12f, 2, PaintedBrick(new Color(0.8f, 0.62f, 0.65f)), "SALON NOVA", new Color(0.25f, 0.1f, 0.2f), false);
            Filler("Commencement Books", -0.5f, lf, 12f, 12f, 2, Brick, "COMMENCEMENT BOOKS", new Color(0.3f, 0.12f, 0.08f), true);
            var store = S("Lincoln Self Storage", 14.5f, lf, 14f, 14f, 2, Style.Industrial, Mats.Corrugated);
            store.ShopFront = false; store.Sign = "SELF STORAGE"; store.SignBoard = new Color(0.9f, 0.5f, 0.05f); store.SignLit = false; store.Cornice = false;
            store.GarageDoors = new[] { -3.5f, 3.5f }; store.GarageW = 3f; store.GarageH = 3f; store.DoorX = 0; store.DoorW = 1.2f;
            B(store);
            Filler("Bayside Dental", 27.5f, lf, 10f, 12f, 1, PaintedBrick(new Color(0.88f, 0.9f, 0.92f)), "BAYSIDE DENTAL", new Color(0.1f, 0.45f, 0.55f), false);
            var fire = S("Fire Station 8", 42f, lf, 16.2f, 11.9f, 2, Style.Industrial, Brick);
            fire.ShopFront = false; fire.GroundH = 5.2f; fire.FloorH = 3.5f; fire.GarageDoors = new[] { -5.1f, 0f, 5.1f };
            fire.GarageW = 4.0f; fire.GarageH = 4.3f; fire.DoorX = 7.4f; fire.DoorW = 1.0f; fire.Sign = "TACOMA FIRE DEPT  ·  STATION 8";
            fire.SignBoard = new Color(0.5f, 0.05f, 0.05f); fire.SignText = new Color(1f, 0.92f, 0.75f); fire.Cornice = true;
            var fireGo = B(fire);
            HoseTower(fireGo.transform);

            // ---------------- west side: locksmith and light industry
            var lock_ = S("Keystone Lock & Key", -128f, -66.5f, 9f, 8.2f, 1, Style.Commercial, PaintedBrick(new Color(0.5f, 0.58f, 0.65f)));
            lock_.GroundH = 4.1f; lock_.DoorX = 1f; lock_.DoorW = 1.1f; lock_.Sign = "KEYSTONE LOCK & KEY";
            lock_.SignBoard = new Color(0.1f, 0.12f, 0.2f); lock_.SignText = new Color(1f, 0.85f, 0.35f);
            B(lock_);
            Warehouse("Puyallup Freight", -150f, -66.5f, 22f, 18f, "PUYALLUP FREIGHT");
            Warehouse("Commencement Bay Marine Supply", -150f, -30f, 24f, 20f, "BAY MARINE SUPPLY");
            Warehouse("Tacoma Cold Storage", -150f, 8f, 26f, 22f, "COLD STORAGE");
            Filler("Yakima Diner", -125f, 13.75f, 10f, 10f, 1, Siding(new Color(0.85f, 0.85f, 0.8f)), "YAKIMA DINER", new Color(0.7f, 0.1f, 0.1f), true, -90f, -116.5f);

            // ---------------- south of S 38th: fuel station, parking structure, Cascade Mall
            SummitFuel();
            ParkingStructure();
            CascadeMall();
            var depot = S("Pierce Transit Depot", 43.5f, -125f, 26f, 13f, 1, Style.Industrial, Mats.Corrugated);
            depot.ShopFront = false; depot.GarageDoors = new[] { -6f, 6f }; depot.GarageW = 4f; depot.GarageH = 4.5f; depot.GroundH = 6f;
            depot.DoorX = 0; depot.DoorW = 1f; depot.Sign = "PIERCE TRANSIT"; depot.SignBoard = new Color(0.1f, 0.3f, 0.6f); depot.Cornice = false;
            depot.Yaw = 90; depot.W = 26; depot.D = 13; depot.Pos = new Vector3(43.5f, CurbH, -125f); // faces west onto Mall Drive
            B(depot);

            // ---------------- South Tacoma hill houses (door points from the Spark layout)
            Houses();
            ValveVault();
        }

        // ------------------------------------------------------------------ building helpers
        static void Filler(string name, float cx, float zf, float w, float d, int floors, Material wall, string sign, Color board,
            bool awning, float yaw = 0, float xOverride = float.NaN)
        {
            var s = S(name, cx, zf, w, d, floors, Style.Commercial, wall, yaw);
            if (!float.IsNaN(xOverride)) s.Pos = new Vector3(xOverride, CurbH, zf);
            s.Sign = sign; s.SignBoard = board; s.SignText = new Color(1f, 0.96f, 0.88f); s.Awning = awning; s.AwningColor = board;
            s.GroundH = floors == 1 ? 4.6f : 4.2f;
            B(s);
        }

        static void Warehouse(string name, float cx, float zf, float w, float d, string sign)
        {
            var s = S(name, cx, zf, w, d, 1, Style.Industrial, Mats.Corrugated);
            s.ShopFront = false; s.GroundH = 7f; s.GarageDoors = new[] { -w / 4, w / 4 }; s.GarageW = 4f; s.GarageH = 4.5f;
            s.DoorX = 0; s.DoorW = 1f; s.Sign = sign; s.SignBoard = new Color(0.2f, 0.22f, 0.25f); s.SignLit = false; s.Cornice = false;
            s.Parapet = 0.4f; s.SideMat = Block(new Color(0.8f, 0.8f, 0.78f));
            B(s);
        }

        static void Canopy(Transform b, float x, float y, float w, float depth)
        {
            var mb = new MB();
            var metal = Mats.Plain("Canopy_Metal", new Color(0.2f, 0.22f, 0.24f), 0.5f, 0.6f);
            mb.Box(metal, new Vector3(x, y, -depth / 2), new Vector3(w, 0.22f, depth), 0, MB.F.All);
            mb.Box(Mats.Emissive("Canopy_Downlight", Color.white, new Color(1f, 0.92f, 0.8f), 1.5f), new Vector3(x, y - 0.115f, -depth / 2), new Vector3(w * 0.6f, 0.01f, 0.2f), 0, MB.F.Bottom);
            foreach (var sx in new[] { -1f, 1f })
                mb.Tube(metal, new Vector3(x + sx * (w / 2 - 0.15f), y + 0.1f, -depth + 0.1f), new Vector3(x + sx * (w / 2 - 0.15f), y + 2.0f, -0.05f), 0.03f);
            mb.Build("Entrance Canopy", b);
        }

        static void Portico(Transform b, float x, float w, float h, int cols)
        {
            var mb = new MB();
            var stone = Mats.PBR("concrete_wall_008", 2f, new Color(0.95f, 0.92f, 0.85f), 0.35f);
            for (int i = 0; i < cols; i++)
            {
                float cx = x - w / 2 + w * (i + 0.5f) / cols;
                mb.Box(stone, new Vector3(cx, 0.15f, -1.6f), new Vector3(0.9f, 0.3f, 0.9f), 0, MB.F.NoBottom);
                mb.Cylinder(stone, new Vector3(cx, 0.3f, -1.6f), 0.32f, h - 0.7f, 16, false, 0.28f);
                mb.Box(stone, new Vector3(cx, h - 0.25f, -1.6f), new Vector3(0.85f, 0.3f, 0.85f), 0, MB.F.All);
            }
            mb.Box(stone, new Vector3(x, h + 0.3f, -1.15f), new Vector3(w + 0.6f, 0.8f, 2.3f), 0, MB.F.All);
            // steps
            for (int st = 0; st < 3; st++)
                mb.Box(stone, new Vector3(x, 0.05f * (st + 1), -2.3f + st * 0.35f), new Vector3(w + 0.6f, 0.1f * (st + 1), 0.4f), 0, MB.F.NoBottom);
            mb.Build("Portico", b);
        }

        static void Atm(Transform b, float x)
        {
            var mb = new MB();
            mb.Box(Mats.Plain("ATM_Body", new Color(0.25f, 0.27f, 0.3f), 0.5f, 0.6f), new Vector3(x, 1.2f, -0.12f), new Vector3(0.8f, 1.5f, 0.25f), 0, MB.F.All);
            mb.Box(Mats.Emissive("ATM_Screen", new Color(0.1f, 0.25f, 0.4f), new Color(0.3f, 0.6f, 1f), 1.4f), new Vector3(x, 1.45f, -0.25f), new Vector3(0.38f, 0.3f, 0.01f), 0, MB.F.Front);
            mb.Build("ATM", b);
            Kit.SignText(b, "ATM", new Vector3(x, 2.15f, -0.26f), 0, 0.7f, 0.25f, new Color(0.3f, 0.8f, 1f), true);
        }

        static void Flagpole(Vector3 p)
        {
            var mb = new MB();
            var steel = Mats.Plain("Steel_Brushed", new Color(0.7f, 0.7f, 0.72f), 0.7f, 0.9f);
            mb.Cylinder(steel, p, 0.08f, 11f, 10, true, 0.05f);
            mb.Box(Mats.Concrete, p + new Vector3(0, 0.15f, 0), new Vector3(1.2f, 0.3f, 1.2f), 0, MB.F.NoBottom);
            // flag: stars field + stripes
            var red = Mats.Plain("Flag_Red", new Color(0.7f, 0.08f, 0.1f), 0.2f);
            var white = Mats.Plain("Flag_White", new Color(0.95f, 0.95f, 0.93f), 0.2f);
            var blue = Mats.Plain("Flag_Blue", new Color(0.08f, 0.12f, 0.35f), 0.2f);
            for (int i = 0; i < 7; i++)
            {
                var m = i % 2 == 0 ? red : white;
                mb.Box(m, p + new Vector3(1.0f, 10.4f - i * 0.15f, 0), new Vector3(1.9f, 0.15f, 0.01f), 0, MB.F.Front | MB.F.Back);
            }
            mb.Box(blue, p + new Vector3(0.45f, 10.18f, -0.006f), new Vector3(0.8f, 0.6f, 0.01f), 0, MB.F.Front | MB.F.Back);
            mb.Build("Flagpole", tProps);
        }

        static void PoliceLot()
        {
            var mb = new MB();
            var wall = Panels(new Color(0.75f, 0.75f, 0.74f));
            float x0 = 8.5f, x1 = 27.6f, z0 = 38.75f, z1 = 49.45f;
            mb.BoxMinMax(wall, new Vector3(x0, CurbH, z0), new Vector3(x0 + 0.3f, CurbH + 2.6f, z1), MB.F.NoBottom);
            mb.BoxMinMax(wall, new Vector3(x1 - 0.3f, CurbH, z0), new Vector3(x1, CurbH + 2.6f, z1), MB.F.NoBottom);
            mb.BoxMinMax(wall, new Vector3(x0, CurbH, z1 - 0.3f), new Vector3(x1 - 5f, CurbH + 2.6f, z1), MB.F.NoBottom);
            mb.BoxMinMax(Mats.AsphaltWorn, new Vector3(x0 + 0.3f, CurbH, z0), new Vector3(x1 - 0.3f, CurbH + 0.01f, z1 - 0.3f), MB.F.Top);
            for (float x = x0 + 2.5f; x < x1 - 4; x += 2.75f)
                mb.Box(Mats.RoadPaintWhite, new Vector3(x, CurbH + 0.014f, z0 + 3f), new Vector3(0.1f, 0.004f, 5f), 0, MB.F.Top);
            // sliding gate
            var steel = Mats.Plain("Gate_Steel", new Color(0.3f, 0.32f, 0.34f), 0.5f, 0.7f);
            for (float x = x1 - 4.9f; x < x1 - 0.3f; x += 0.15f)
                mb.Box(steel, new Vector3(x, CurbH + 1.2f, z1 - 0.15f), new Vector3(0.04f, 2.4f, 0.04f), 0, MB.F.All);
            mb.Box(steel, new Vector3(x1 - 2.6f, CurbH + 2.35f, z1 - 0.15f), new Vector3(4.7f, 0.1f, 0.08f), 0, MB.F.All);
            mb.Build("Police Secure Lot", tTown, true);
            Vehicles.Place(VKind.Police, new Color(0.08f, 0.08f, 0.1f), new Vector3(11f, CurbH, 42.3f), 180, tVehicles, "Police Car Lot 1");
            Vehicles.Place(VKind.Police, new Color(0.08f, 0.08f, 0.1f), new Vector3(16.5f, CurbH, 42.3f), 180, tVehicles, "Police Car Lot 2");
            Vehicles.Place(VKind.Van, new Color(0.9f, 0.9f, 0.9f), new Vector3(22.5f, CurbH, 42.8f), 180, tVehicles, "Police Van");
        }

        static void OlympicSign()
        {
            var root = L.Root("Olympic Peninsula Sign");
            var mb = new MB();
            var green = Mats.Plain("Highway_Green", new Color(0.0f, 0.32f, 0.18f), 0.45f);
            var steel = Mats.Plain("Steel_Galv", new Color(0.62f, 0.64f, 0.66f), 0.5f, 0.8f);
            var p = root.P;
            mb.Cylinder(steel, p + new Vector3(-2.6f, 0, 0.1f), 0.1f, 5.6f);
            mb.Cylinder(steel, p + new Vector3(2.6f, 0, 0.1f), 0.1f, 5.6f);
            mb.Box(green, p + new Vector3(0, 4.3f, 0), new Vector3(6.4f, 2.6f, 0.08f), 0, MB.F.All);
            mb.Box(Mats.Plain("Highway_White", Color.white, 0.4f), p + new Vector3(0, 4.3f, -0.045f), new Vector3(6.25f, 2.45f, 0.005f), 0, MB.F.Front);
            mb.Box(green, p + new Vector3(0, 4.3f, -0.05f), new Vector3(6.1f, 2.3f, 0.005f), 0, MB.F.Front);
            var go = mb.Build("Olympic Peninsula Sign", tProps);
            Kit.SignText(go.transform, "OLYMPIC PENINSULA", p + new Vector3(0, 4.85f, -0.07f), 0, 5.6f, 0.7f, Color.white, false);
            Kit.SignText(go.transform, "SR 16  ↖  Gig Harbor · Bremerton", p + new Vector3(0, 3.95f, -0.07f), 0, 5.6f, 0.55f, Color.white, false);
        }

        static void OrtegaLot()
        {
            var mb = new MB();
            Fence(mb, new Vector3(-101f, CurbH, 14.5f), new Vector3(-89f, CurbH, 14.5f));
            Fence(mb, new Vector3(-101f, CurbH, 14.5f), new Vector3(-101f, CurbH, 34f));
            Fence(mb, new Vector3(-89f, CurbH, 14.5f), new Vector3(-89f, CurbH, 22f));
            mb.BoxMinMax(Mats.Gravel, new Vector3(-100.8f, CurbH, 14.7f), new Vector3(-89.2f, CurbH + 0.02f, 34f), MB.F.Top);
            // shed
            mb.BoxMinMax(Mats.Corrugated, new Vector3(-100.5f, CurbH, 29f), new Vector3(-95f, CurbH + 3f, 33.5f), MB.F.NoBottom);
            mb.Build("Ortega Lot", tTown, true);
            Vehicles.Place(VKind.Van, new Color(0.55f, 0.48f, 0.35f), new Vector3(-94.5f, CurbH, 25f), 160, tVehicles, "Ortega Old Van");
            for (int i = 0; i < 5; i++) Props.Place("old_tyre", new Vector3(-99.5f + (i % 2) * 0.3f, CurbH + i * 0.25f, 18f), i * 17, tProps);
        }

        public static void Fence(MB mb, Vector3 a, Vector3 b, float h = 2.1f)
        {
            var post = Mats.Plain("Fence_Post", new Color(0.55f, 0.57f, 0.58f), 0.5f, 0.8f);
            var mesh = Mats.ClearGlass("ChainLink", new Color(0.35f, 0.37f, 0.38f, 0.35f));
            float len = Vector3.Distance(a, b);
            var dir = (b - a).normalized;
            int n = Mathf.Max(1, Mathf.CeilToInt(len / 2.5f));
            for (int i = 0; i <= n; i++)
                mb.Cylinder(post, a + dir * (len * i / n), 0.035f, h, 8);
            mb.Tube(post, a + Vector3.up * h, b + Vector3.up * h, 0.025f);
            var side = Vector3.Cross(Vector3.up, dir) * 0.005f;
            mb.QuadFacing(mesh, a + Vector3.up * 0.05f + side, a + Vector3.up * h + side, b + Vector3.up * h + side, b + Vector3.up * 0.05f + side, side);
            mb.QuadFacing(mesh, a + Vector3.up * 0.05f - side, a + Vector3.up * h - side, b + Vector3.up * h - side, b + Vector3.up * 0.05f - side, -side);
        }

        static void GardenCenter(Vector3 corner)
        {
            var mb = new MB();
            Fence(mb, corner + new Vector3(0, 0, 0.5f), corner + new Vector3(5.5f, 0, 0.5f), 2.4f);
            Fence(mb, corner + new Vector3(5.5f, 0, 0.5f), corner + new Vector3(5.5f, 0, 14f), 2.4f);
            mb.Build("Garden Center Fence", tTown, true);
            for (int i = 0; i < 6; i++)
                Props.Place(i % 2 == 0 ? "potted_plant_01" : "potted_plant_02", corner + new Vector3(1f + (i % 3) * 1.4f, 0, 2f + (i / 3) * 1.8f), i * 40, tProps);
            Props.Place("wooden_crate_01", corner + new Vector3(4.2f, 0, 6f), 10, tProps);
        }

        static void HoseTower(Transform fire)
        {
            var mb = new MB();
            float x = 8.1f + 1.6f;
            mb.BoxMinMax(Brick, new Vector3(8.1f, 0, 1.5f), new Vector3(11.3f, 15f, 4.7f), MB.F.NoBottom);
            mb.Box(Mats.Trim, new Vector3(x, 15.1f, 3.1f), new Vector3(3.6f, 0.25f, 3.6f), 0, MB.F.All);
            for (float y = 3; y < 14; y += 3)
                mb.Box(Mats.WindowDark, new Vector3(x, y, 1.48f), new Vector3(0.8f, 1.4f, 0.02f), 0, MB.F.Front);
            mb.Build("Hose Tower", fire);
        }

        // ------------------------------------------------------------------ south district
        static void SummitFuel()
        {
            var kiosk = S("Summit Fuel Kiosk", -88f, -109.75f, 12f, 10f, 1, Style.Commercial, PaintedBrick(new Color(0.9f, 0.9f, 0.88f)));
            kiosk.Pos = new Vector3(-88f, CurbH, -109.75f);
            kiosk.GroundH = 4.2f; kiosk.Sign = "SUMMIT MART"; kiosk.SignBoard = new Color(0.05f, 0.25f, 0.55f); kiosk.SignText = Color.white;
            kiosk.DoorX = -88.6f - -88f; kiosk.InteriorTint = new Color(1f, 1f, 0.96f);
            B(kiosk);
            var mb = new MB();
            var white = Mats.Plain("Canopy_White", new Color(0.92f, 0.92f, 0.9f), 0.4f);
            var blue = Mats.Plain("Summit_Blue", new Color(0.05f, 0.25f, 0.55f), 0.5f);
            var c = new Vector3(-97f, CurbH, -119.5f);
            mb.Box(white, c + new Vector3(0, 5.3f, 0), new Vector3(16f, 0.5f, 10f), 0, MB.F.All);
            mb.Box(blue, c + new Vector3(0, 5.3f, 0), new Vector3(16.06f, 0.5f, 10.06f), 0, MB.F.Front | MB.F.Back | MB.F.Left | MB.F.Right);
            var lights = Mats.Emissive("Canopy_Light", Color.white, new Color(1f, 0.98f, 0.95f), 3f);
            for (float x = -6; x <= 6; x += 4) for (float z = -3; z <= 3; z += 3)
                mb.Box(lights, c + new Vector3(x, 5.04f, z), new Vector3(0.8f, 0.02f, 0.8f), 0, MB.F.Bottom);
            foreach (var px in new[] { -4f, 4f })
            {
                mb.Box(Mats.Concrete, c + new Vector3(px, 0.1f, 0), new Vector3(1.4f, 0.2f, 7f), 0, MB.F.NoBottom);
                mb.Box(white, c + new Vector3(px, 2.7f, 0), new Vector3(0.5f, 5.2f, 0.5f), 0, MB.F.NoBottom);
                foreach (var pz in new[] { -2.2f, 2.2f })
                {
                    mb.Box(Mats.Plain("Pump_Body", new Color(0.85f, 0.86f, 0.88f), 0.6f, 0.3f), c + new Vector3(px, 1.0f, pz), new Vector3(0.7f, 1.8f, 0.5f), 0, MB.F.NoBottom);
                    mb.Box(blue, c + new Vector3(px, 1.75f, pz), new Vector3(0.72f, 0.3f, 0.52f), 0, MB.F.All);
                    mb.Box(Mats.Emissive("Pump_Screen", new Color(0.05f, 0.1f, 0.1f), new Color(0.3f, 1f, 0.6f), 0.8f), c + new Vector3(px - 0.36f, 1.35f, pz), new Vector3(0.01f, 0.22f, 0.32f), 0, MB.F.Left);
                }
            }
            // price pylon by S 38th
            var py = new Vector3(-108f, CurbH, -95f);
            mb.Box(blue, py + new Vector3(0, 3.5f, 0), new Vector3(2.4f, 7f, 0.6f), 0, MB.F.NoBottom);
            mb.Box(Mats.Plain("Pylon_Panel", new Color(0.95f, 0.95f, 0.93f), 0.4f), py + new Vector3(0, 3.0f, -0.31f), new Vector3(2.1f, 3.6f, 0.01f), 0, MB.F.Front);
            var go = mb.Build("Summit Fuel Forecourt", tTown, true);
            Kit.SignText(go.transform, "SUMMIT", py + new Vector3(0, 6.1f, -0.32f), 0, 2.1f, 0.8f, Color.white, true);
            Kit.SignText(go.transform, "REG  4.89\nPLUS 5.19\nDSL  5.59", py + new Vector3(0, 3.0f, -0.33f), 0, 1.9f, 3.0f, new Color(0.9f, 0.1f, 0.05f), true);
            Kit.SignText(go.transform, "SUMMIT FUEL", c + new Vector3(0, 5.3f, -5.06f), 0, 8f, 0.42f, Color.white, true);
            // stockroom shed and propane cage
            var shed = new MB();
            shed.BoxMinMax(Block(new Color(0.8f, 0.8f, 0.78f)), new Vector3(-89.15f, CurbH, -120.4f), new Vector3(-82.85f, CurbH + 3.3f, -117.1f), MB.F.NoBottom);
            shed.Build("Summit Mart Back Room", tTown, true);
            Props.Place("propane_tank", new Vector3(-83.5f, CurbH, -113.5f), 0, tProps);
            Props.Place("propane_tank", new Vector3(-83.0f, CurbH, -113.5f), 30, tProps);
        }

        static void ParkingStructure()
        {
            var mb = new MB();
            var conc = Mats.PBR("concrete_floor_02", 4f, new Color(0.8f, 0.8f, 0.78f), 0.4f);
            float x0 = -64f, x1 = -41.5f, z0 = -148f, z1 = -110f, deck = 4.9f;
            mb.BoxMinMax(Mats.AsphaltWorn, new Vector3(x0, 0, z0), new Vector3(x1, CurbH, z1), MB.F.Top);
            mb.BoxMinMax(conc, new Vector3(x0 + 4.5f, deck - 0.35f, z0), new Vector3(x1, deck, z1), MB.F.All);
            // perimeter upstands with a painted band
            var band = Mats.Paint("Parking_Band", new Color(0.85f, 0.4f, 0.1f));
            mb.BoxMinMax(conc, new Vector3(x0 + 4.5f, deck, z0), new Vector3(x1, deck + 1.1f, z0 + 0.25f), MB.F.NoBottom);
            mb.BoxMinMax(conc, new Vector3(x0 + 4.5f, deck, z1 - 0.25f), new Vector3(x1, deck + 1.1f, z1), MB.F.NoBottom);
            mb.BoxMinMax(conc, new Vector3(x1 - 0.25f, deck, z0), new Vector3(x1, deck + 1.1f, z1), MB.F.NoBottom);
            mb.BoxMinMax(band, new Vector3(x1 - 0.26f, deck + 0.75f, z0), new Vector3(x1 + 0.01f, deck + 0.95f, z1), MB.F.Right);
            for (float x = x0 + 6f; x < x1; x += 8f)
            for (float z = z0 + 2f; z < z1; z += 9f)
                mb.Box(conc, new Vector3(x, (deck - 0.35f) / 2, z), new Vector3(0.6f, deck - 0.35f, 0.6f), 0, MB.F.NoBottom & ~MB.F.Top);
            for (float z = z0 + 1; z < z1 - 3; z += 2.7f)
                mb.Box(Mats.RoadPaintWhite, new Vector3(x1 - 3f, deck + 0.004f, z), new Vector3(5f, 0.004f, 0.1f), 0, MB.F.Top);
            // ramp up to the deck along the west edge (Spark: Ramp Up 1 at x = -60)
            float rz0 = -140f, rz1 = -110f;
            var a = new Vector3(x0 + 0.3f, CurbH, rz0);
            var b = new Vector3(x0 + 0.3f, deck, rz1);
            var cc = new Vector3(x0 + 4.4f, deck, rz1);
            var d = new Vector3(x0 + 4.4f, CurbH, rz0);
            mb.QuadFacing(conc, a, b, cc, d, Vector3.up);
            mb.QuadFacing(conc, a, b, cc, d, Vector3.down);
            mb.Tube(Mats.Plain("Rail_Yellow", new Color(0.95f, 0.75f, 0.1f), 0.5f), a + Vector3.up * 1f, b + Vector3.up * 1f, 0.04f);
            // elevator tower (Spark: mall elevator at -41.3, -125.75)
            mb.BoxMinMax(Panels(new Color(0.85f, 0.85f, 0.83f)), new Vector3(-43f, 0, -128f), new Vector3(-39.6f, 9f, -123.5f), MB.F.NoBottom);
            mb.Box(Mats.WindowBlue, new Vector3(-39.58f, 4.5f, -125.75f), new Vector3(0.02f, 7f, 2.6f), 0, MB.F.Right);
            var go = mb.Build("Cascade Parking Structure", tTown, true);
            Kit.SignText(go.transform, "P", new Vector3(-39.5f, 7.6f, -125.75f), 90, 1.4f, 1.4f, new Color(0.2f, 0.5f, 1f), true);
            Kit.SignText(go.transform, "CASCADE MALL PARKING", new Vector3(-40.5f, deck + 0.85f, -137f), 90, 10f, 0.5f, Color.white, false);
            var rnd = new Random(7);
            for (float z = z0 + 2.5f; z < z1 - 3; z += 2.7f)
                if (rnd.NextDouble() < 0.55)
                    Vehicles.Place(RandomCar(rnd), Vehicles.Palette[rnd.Next(Vehicles.Palette.Length)], new Vector3(x1 - 3f, deck, z + 1.35f), 90, tVehicles);
        }

        static void CascadeMall()
        {
            var s = S("Cascade Mall", -6f, -148f, 70.6f, 42.9f, 2, Style.BigBox, Panels(new Color(0.88f, 0.85f, 0.8f)));
            s.GroundH = 5.6f; s.FloorH = 5.2f; s.ShopFront = false; s.DoorX = 5f; s.DoorW = 3.2f; s.WindowsOnSides = false;
            s.Yaw = 180; s.Pos = new Vector3(-6f, CurbH, -148f);
            // front faces north (towards the parking lot): yaw 180 puts local -z on world +z
            s.Sign = null;
            var go = B(s);
            var mb = new MB();
            var glass = Mats.WindowBlue;
            var frame = Mats.TrimDark;
            // glass entrance atriums (mall entrance and FreshWay entrance)
            foreach (var (lx, name, col) in new[] { (5f, "CASCADE MALL", new Color(0.95f, 0.95f, 0.95f)), (-19f, "FreshWay", new Color(0.2f, 0.75f, 0.3f)) })
            {
                mb.BoxMinMax(glass, new Vector3(lx - 5f, 0, -3.2f), new Vector3(lx + 5f, 8.5f, 0), MB.F.Front | MB.F.Left | MB.F.Right | MB.F.Top);
                for (float x = lx - 5f; x <= lx + 5.01f; x += 1.25f)
                    mb.Box(frame, new Vector3(x, 4.25f, -3.22f), new Vector3(0.08f, 8.5f, 0.08f), 0, MB.F.All);
                mb.Box(frame, new Vector3(lx, 8.55f, -1.6f), new Vector3(10.2f, 0.2f, 3.4f), 0, MB.F.All);
                mb.Box(Mats.ShopGlass, new Vector3(lx, 1.3f, -3.25f), new Vector3(3.2f, 2.6f, 0.02f), 0, MB.F.Front);
                Kit.SignText(go.transform, name, new Vector3(lx, 9.6f, -0.4f), 0, 9.5f, 1.4f, col, true);
            }
            // tenant signs along the facade
            var tenants = new[] { ("SPORTS ZONE", -31f, new Color(1f, 0.45f, 0.1f)), ("MODA", 19f, new Color(1f, 1f, 1f)), ("TECHHUB", 29f, new Color(0.3f, 0.75f, 1f)), ("FOOD COURT", -7f, new Color(1f, 0.85f, 0.3f)) };
            foreach (var (t, x, c) in tenants)
            {
                mb.Box(Mats.Paint("Mall_Band", new Color(0.25f, 0.27f, 0.3f)), new Vector3(x, 6.6f, -0.12f), new Vector3(7f, 1.2f, 0.2f), 0, MB.F.All);
                Kit.SignText(go.transform, t, new Vector3(x, 6.6f, -0.24f), 0, 6.4f, 0.9f, c, true);
            }
            mb.Build("Mall Entrances", go.transform, true);
            // lot lighting columns and carts corral handled by street furniture
            var rnd = new Random(11);
            for (int row = 0; row < 4; row++)
            {
                float zr = -104f - row * 12f - (row % 2 == 0 ? 0 : 5.4f) - 2.6f;
                for (float x = -34.65f; x < 24; x += 2.7f)
                    if (rnd.NextDouble() < 0.45)
                        Vehicles.Place(RandomCar(rnd), Vehicles.Palette[rnd.Next(Vehicles.Palette.Length)], new Vector3(x, 0.01f, zr), row % 2 == 0 ? 180 : 0, tVehicles);
            }
        }

        static VKind RandomCar(Random rnd)
        {
            double p = rnd.NextDouble();
            return p < 0.4 ? VKind.Sedan : p < 0.6 ? VKind.SUV : p < 0.78 ? VKind.Hatch : p < 0.93 ? VKind.Pickup : VKind.Van;
        }

        // ------------------------------------------------------------------ hill houses
        static void Houses()
        {
            // (door id, plan, floors, siding colour, facing yaw)
            var plans = new Dictionary<string, (float w, float d, int floors, Color c, string label)>
            {
                ["house1_door"] = (7.6f, 9.5f, 2, new Color(0.75f, 0.8f, 0.85f), "House 1"),
                ["house_hannah"] = (7.6f, 9.5f, 1, new Color(0.85f, 0.8f, 0.65f), "Hannah's House"),
                ["house3_door"] = (11f, 9f, 1, new Color(0.62f, 0.7f, 0.62f), "House 3"),
                ["house4_door"] = (7.6f, 9.5f, 1, new Color(0.9f, 0.88f, 0.82f), "House 4"),
                ["house5_door"] = (7.6f, 9.5f, 2, new Color(0.68f, 0.6f, 0.55f), "House 5"),
                ["house6_door"] = (11f, 9f, 1, new Color(0.78f, 0.72f, 0.6f), "House 6 (Ray)"),
                ["house7_door"] = (8f, 9.5f, 1, new Color(0.6f, 0.68f, 0.75f), "House 7"),
                ["house8_door"] = (8f, 9.5f, 2, new Color(0.85f, 0.85f, 0.8f), "House 8"),
            };
            int seed = 3;
            foreach (var kv in plans)
            {
                var door = L.Point(kv.Key);
                if (door == null) { Debug.LogWarning("door point missing " + kv.Key); continue; }
                bool west = kv.Key == "house7_door" || kv.Key == "house8_door";
                var p = door.P;
                float yaw = west ? 90f : 0f;
                var q0 = Quaternion.Euler(0, yaw, 0);
                Vector3 front = p + q0 * new Vector3(0, 0, 0.3f) - q0 * Vector3.forward * 0f;
                front.y = 0;
                float doorX = 0;
                if (kv.Key == "house3_door" || kv.Key == "house6_door") doorX = 2.5f;
                var center = front - q0 * new Vector3(doorX, 0, 0);
                float baseY = p.y - 0.6f;
                var s = new BuildingSpec
                {
                    Name = kv.Value.label, Pos = new Vector3(center.x, baseY, center.z), Yaw = yaw, W = kv.Value.w, D = kv.Value.d,
                    Floors = kv.Value.floors, GroundH = 2.9f, FloorH = 2.8f, Style = Style.House,
                    WallMat = Siding(kv.Value.c), DoorX = doorX, Seed = seed++
                };
                Kit.Build(s, tTown);
                // driveway / front path down to the street
                var mb = new MB();
                var q = Quaternion.Euler(0, yaw, 0);
                var walk = center + q * new Vector3(doorX, 0, -2.6f);
                mb.Box(Mats.Concrete, new Vector3(walk.x, HillH(walk.x, walk.z) + 0.02f, walk.z), new Vector3(1.2f, 0.06f, 1.6f), yaw, MB.F.Top);
                var drive = center + q * new Vector3(kv.Value.w / 2 + 1.8f, 0, 3f);
                mb.Box(Mats.Concrete, new Vector3(drive.x, HillH(drive.x, drive.z) + 0.03f, drive.z), new Vector3(3f, 0.06f, 9f), yaw, MB.F.Top);
                mb.Build(kv.Value.label + " Paths", tTown);
                Vehicles.Place(RandomCar(new Random(seed)), Vehicles.Palette[seed % Vehicles.Palette.Length],
                    new Vector3(drive.x, HillH(drive.x, drive.z) + 0.06f, drive.z), yaw + 180, tVehicles, kv.Value.label + " Car");
            }
            // storm cellar hatch for Ray's bunker and the dug garden bunker (backyards)
            var h = new MB();
            var steel = Mats.Plain("Cellar_Steel", new Color(0.35f, 0.38f, 0.36f), 0.4f, 0.6f);
            foreach (var p in new[] { new Vector3(-126f, HillTop, -152.5f), new Vector3(-151f, HillTop, -122.8f) })
            {
                h.Box(Mats.Concrete, p + new Vector3(0, 0.2f, 0), new Vector3(2.4f, 0.4f, 2.0f), 0, MB.F.NoBottom);
                h.QuadFacing(steel, p + new Vector3(-1f, 0.41f, -0.8f), p + new Vector3(-1f, 0.75f, 0.8f), p + new Vector3(1f, 0.75f, 0.8f), p + new Vector3(1f, 0.41f, -0.8f), Vector3.up);
            }
            h.Build("Cellar Hatches", tTown, true);
        }

        static void ValveVault()
        {
            var mb = new MB();
            var conc = Mats.PBR("concrete_wall_008", 2.5f, new Color(0.66f, 0.66f, 0.64f), 0.3f);
            // portal block in the hill wall, door faces east (Spark: Vault Door -114.8, -155.5; vehicle door -114.6, -150)
            mb.BoxMinMax(conc, new Vector3(-117.2f, 0, -162f), new Vector3(-114.8f, 5.2f, -147.5f), MB.F.NoBottom);
            mb.BoxMinMax(conc, new Vector3(-115.2f, 4.9f, -162.5f), new Vector3(-113.8f, 5.4f, -147f), MB.F.All);
            var door = Mats.Plain("Blast_Door", new Color(0.32f, 0.36f, 0.33f), 0.45f, 0.7f);
            mb.Box(door, new Vector3(-114.78f, 1.15f, -155.5f), new Vector3(0.06f, 2.3f, 1.3f), 0, MB.F.All);
            mb.Box(Mats.Corrugated, new Vector3(-114.78f, 1.7f, -150.6f), new Vector3(0.06f, 3.4f, 3.4f), 0, MB.F.All);
            mb.Box(Mats.Plain("Hazard_Yellow", new Color(0.95f, 0.75f, 0.05f), 0.4f), new Vector3(-114.76f, 0.15f, -153.1f), new Vector3(0.05f, 0.3f, 10f), 0, MB.F.Right);
            // compound fence and gate
            Fence(mb, new Vector3(-114.8f, 0, -163f), new Vector3(-104f, 0, -163f));
            Fence(mb, new Vector3(-104f, 0, -163f), new Vector3(-104f, 0, -154f));
            Fence(mb, new Vector3(-104f, 0, -149f), new Vector3(-104f, 0, -145f));
            Fence(mb, new Vector3(-114.8f, 0, -145f), new Vector3(-104f, 0, -145f));
            // escape hatch kiosk on the hill top (Spark: -129.8, 6.6, -151.5)
            mb.BoxMinMax(conc, new Vector3(-131f, HillTop, -152.7f), new Vector3(-128.6f, 6.55f, -150.3f), MB.F.NoBottom);
            mb.Box(door, new Vector3(-129.8f, 6.6f, -151.5f), new Vector3(1.2f, 0.08f, 1.2f), 0, MB.F.All);
            var go = mb.Build("Valve Vault 9 Exterior", tTown, true);
            Kit.SignText(go.transform, "NW GAS  ·  VALVE VAULT 9\nAUTHORIZED PERSONNEL ONLY", new Vector3(-114.7f, 3.6f, -155.5f), -90, 4f, 0.9f,
                new Color(0.95f, 0.9f, 0.3f), false);
        }
    }
}
