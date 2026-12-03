import { Container, getContainer } from "@cloudflare/containers";

export interface Env {
  WPRS: DurableObjectNamespace<WprsContainer>;
  DATABASE_URL: string;
  R2_BUCKET?: string;
  R2_ENDPOINT?: string;
  R2_ACCESS_KEY_ID?: string;
  R2_SECRET_ACCESS_KEY?: string;
  R2_PUBLIC_URL?: string;
  WPRS_STORAGE_DRIVER?: string;
  WPRS_SECRET_SEED?: string;
}

export class WprsContainer extends Container<Env> {
  defaultPort = 8080;
  sleepAfter = "15m";

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    this.envVars = {
      PORT: "8080",
      DATABASE_URL: env.DATABASE_URL ?? "",
      WPRS_STORAGE_DRIVER: env.WPRS_STORAGE_DRIVER ?? (env.R2_BUCKET ? "s3" : "local"),
      R2_BUCKET: env.R2_BUCKET ?? "",
      R2_ENDPOINT: env.R2_ENDPOINT ?? "",
      R2_ACCESS_KEY_ID: env.R2_ACCESS_KEY_ID ?? "",
      R2_SECRET_ACCESS_KEY: env.R2_SECRET_ACCESS_KEY ?? "",
      R2_PUBLIC_URL: env.R2_PUBLIC_URL ?? "",
      WPRS_SECRET_SEED: env.WPRS_SECRET_SEED ?? "",
    };
  }
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const container = getContainer(env.WPRS, "primary");
    return container.fetch(request);
  },
};
