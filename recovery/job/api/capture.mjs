import { handleSchedule } from "@vercel/schedules";
import { runScheduledCapture } from "../dist/capture.mjs";
export const POST = handleSchedule(async metadata => runScheduledCapture(metadata));
