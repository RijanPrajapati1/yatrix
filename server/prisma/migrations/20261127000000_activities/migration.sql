-- CreateEnum
CREATE TYPE "activity_type" AS ENUM ('walking', 'running', 'cycling');

-- CreateTable
CREATE TABLE "activities" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "type" "activity_type" NOT NULL,
    "start_time" TIMESTAMPTZ(3) NOT NULL,
    "end_time" TIMESTAMPTZ(3),
    "duration_sec" INTEGER NOT NULL,
    "distance_km" DOUBLE PRECISION NOT NULL,
    "avg_speed_kmh" DOUBLE PRECISION NOT NULL,
    "max_speed_kmh" DOUBLE PRECISION NOT NULL,
    "avg_pace_min_km" DOUBLE PRECISION,
    "steps" INTEGER,
    "calories" DOUBLE PRECISION NOT NULL,
    "elevation_gain_m" DOUBLE PRECISION NOT NULL,
    "point_count" INTEGER NOT NULL DEFAULT 0,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "activities_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "activity_points" (
    "activity_id" UUID NOT NULL,
    "seq" INTEGER NOT NULL,
    "lat" DOUBLE PRECISION NOT NULL,
    "lng" DOUBLE PRECISION NOT NULL,
    "altitude" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "accuracy" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "speed" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "heading" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "recorded_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "activity_points_pkey" PRIMARY KEY ("activity_id","seq")
);

-- CreateIndex
CREATE INDEX "activities_user_id_start_time_id_idx" ON "activities"("user_id", "start_time" DESC, "id" DESC);

-- AddForeignKey
ALTER TABLE "activities" ADD CONSTRAINT "activities_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "activity_points" ADD CONSTRAINT "activity_points_activity_id_fkey" FOREIGN KEY ("activity_id") REFERENCES "activities"("id") ON DELETE CASCADE ON UPDATE CASCADE;


-- Hand-written: Prisma does not model CHECK constraints.
ALTER TABLE "activities" ADD CONSTRAINT "activities_stats_non_negative" CHECK (
  "duration_sec" >= 0 AND "distance_km" >= 0 AND "avg_speed_kmh" >= 0 AND "max_speed_kmh" >= 0
  AND ("avg_pace_min_km" IS NULL OR "avg_pace_min_km" >= 0)
  AND ("steps" IS NULL OR "steps" >= 0)
  AND "calories" >= 0 AND "elevation_gain_m" >= 0 AND "point_count" >= 0
);
ALTER TABLE "activities" ADD CONSTRAINT "activities_end_after_start" CHECK ("end_time" IS NULL OR "end_time" >= "start_time");
ALTER TABLE "activity_points" ADD CONSTRAINT "activity_points_seq_non_negative" CHECK ("seq" >= 0);
ALTER TABLE "activity_points" ADD CONSTRAINT "activity_points_lat_lng_range" CHECK ("lat" BETWEEN -90 AND 90 AND "lng" BETWEEN -180 AND 180);
