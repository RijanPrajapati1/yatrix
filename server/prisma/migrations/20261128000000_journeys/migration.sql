-- CreateEnum
CREATE TYPE "journey_visibility" AS ENUM ('private', 'followers', 'public');

-- CreateEnum
CREATE TYPE "journey_stop_kind" AS ENUM ('note', 'photo', 'place');

-- CreateTable
CREATE TABLE "journeys" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "title" VARCHAR(120) NOT NULL,
    "description" VARCHAR(2000) NOT NULL DEFAULT '',
    "start_date" TIMESTAMPTZ(3) NOT NULL,
    "end_date" TIMESTAMPTZ(3),
    "visibility" "journey_visibility" NOT NULL DEFAULT 'private',
    "distance_km" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "point_count" INTEGER NOT NULL DEFAULT 0,
    "stop_count" INTEGER NOT NULL DEFAULT 0,
    "cover_url" VARCHAR(2048),
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "journeys_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "journey_points" (
    "journey_id" UUID NOT NULL,
    "seq" INTEGER NOT NULL,
    "lat" DOUBLE PRECISION NOT NULL,
    "lng" DOUBLE PRECISION NOT NULL,
    "altitude" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "accuracy" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "recorded_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "journey_points_pkey" PRIMARY KEY ("journey_id","seq")
);

-- CreateTable
CREATE TABLE "journey_stops" (
    "id" UUID NOT NULL,
    "journey_id" UUID NOT NULL,
    "kind" "journey_stop_kind" NOT NULL,
    "title" VARCHAR(120),
    "text" VARCHAR(4000),
    "photo_url" VARCHAR(2048),
    "place_name" VARCHAR(200),
    "lat" DOUBLE PRECISION,
    "lng" DOUBLE PRECISION,
    "recorded_at" TIMESTAMPTZ(3) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "journey_stops_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "journeys_user_id_start_date_id_idx" ON "journeys"("user_id", "start_date" DESC, "id" DESC);

-- CreateIndex
CREATE INDEX "journey_stops_journey_id_recorded_at_id_idx" ON "journey_stops"("journey_id", "recorded_at", "id");

-- AddForeignKey
ALTER TABLE "journeys" ADD CONSTRAINT "journeys_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "journey_points" ADD CONSTRAINT "journey_points_journey_id_fkey" FOREIGN KEY ("journey_id") REFERENCES "journeys"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "journey_stops" ADD CONSTRAINT "journey_stops_journey_id_fkey" FOREIGN KEY ("journey_id") REFERENCES "journeys"("id") ON DELETE CASCADE ON UPDATE CASCADE;


-- Hand-written: Prisma does not model CHECK constraints.
ALTER TABLE "journeys" ADD CONSTRAINT "journeys_stats_non_negative" CHECK (
  "distance_km" >= 0 AND "point_count" >= 0 AND "stop_count" >= 0
);
ALTER TABLE "journeys" ADD CONSTRAINT "journeys_end_after_start" CHECK ("end_date" IS NULL OR "end_date" >= "start_date");
ALTER TABLE "journeys" ADD CONSTRAINT "journeys_title_not_blank" CHECK (length(btrim("title")) > 0);
ALTER TABLE "journey_points" ADD CONSTRAINT "journey_points_seq_non_negative" CHECK ("seq" >= 0);
ALTER TABLE "journey_points" ADD CONSTRAINT "journey_points_lat_lng_range" CHECK ("lat" BETWEEN -90 AND 90 AND "lng" BETWEEN -180 AND 180);
ALTER TABLE "journey_stops" ADD CONSTRAINT "journey_stops_lat_lng_pair" CHECK (("lat" IS NULL) = ("lng" IS NULL));
ALTER TABLE "journey_stops" ADD CONSTRAINT "journey_stops_lat_lng_range" CHECK (
  ("lat" IS NULL OR "lat" BETWEEN -90 AND 90) AND ("lng" IS NULL OR "lng" BETWEEN -180 AND 180)
);
ALTER TABLE "journey_stops" ADD CONSTRAINT "journey_stops_kind_requires" CHECK (
  ("kind" <> 'note' OR "text" IS NOT NULL)
  AND ("kind" <> 'photo' OR "photo_url" IS NOT NULL)
  AND ("kind" <> 'place' OR ("lat" IS NOT NULL AND "lng" IS NOT NULL))
);
