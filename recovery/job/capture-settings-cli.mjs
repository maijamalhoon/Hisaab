import path from "node:path";
import {
  captureSettings,
  stageCaptureSettings,
  verifyCaptureArchive,
} from "./capture-settings.mjs";
let phase = "input";
try {
  let input = "";
  for await (const chunk of process.stdin) {
    input += chunk;
    if (Buffer.byteLength(input) > 16384) throw Error();
  }
  const request = JSON.parse(input);
  const rehearsal = process.argv[2] === "--rehearse" &&
    process.argv.length === 3;
  const config = rehearsal ? request.capture : request;
  input = "";
  captureSettings(config);
  if (process.argv[2] === "--validate" && process.argv.length === 3) {
    console.log(
      JSON.stringify({
        status: "capture-settings-input-verified",
        secretValuesIncluded: false,
        providerContacted: false,
      }),
    );
  } else if (process.argv[2] === "--verify" && process.argv.length === 3) {
    phase = "archive-verification";
    console.log(JSON.stringify(await verifyCaptureArchive(config)));
  } else if (rehearsal) {
    phase = "restore-input";
    const { rehearseCapture } = await import("./rehearse-capture.mjs");
    console.log(JSON.stringify(
      await rehearseCapture(request, {
        observe: (value) => {
          phase = value;
        },
      }),
    ));
  } else {
    if (process.argv.length !== 2) throw Error();
    phase = "provider-staging";
    console.log(JSON.stringify(
      await stageCaptureSettings(config, {
        directory: path.resolve(
          process.env.LOCALAPPDATA ?? "",
          "Hisaab",
          "Operations",
        ),
        observe: (value) => {
          phase = value;
        },
      }),
    ));
  }
} catch {
  console.log(
    JSON.stringify({
      status: "capture-settings-stopped",
      phase,
      secretValuesIncluded: false,
      captureActivated: false,
      scheduleActivated: false,
    }),
  );
  process.exitCode = 1;
}
