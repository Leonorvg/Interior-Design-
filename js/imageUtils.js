// Shared image-file processing helpers: reading a File into an <img>,
// downscaling + re-encoding as JPEG for compact storage, a "cover" crop to
// a target aspect ratio (like CSS background-size: cover) so an uploaded
// photo fills a face/tile without distorting its proportions, and a cheap
// average-color sample used to tint the rest of an object to match.

export function readImageFile(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error("Couldn't read that file."));
    reader.onload = () => {
      const img = new Image();
      img.onerror = () => reject(new Error("Couldn't decode that image."));
      img.onload = () => resolve(img);
      img.src = reader.result;
    };
    reader.readAsDataURL(file);
  });
}

export function toDataURL(img, maxDim, quality = 0.86) {
  const scale = Math.min(1, maxDim / Math.max(img.width, img.height));
  const w = Math.round(img.width * scale);
  const h = Math.round(img.height * scale);
  const canvas = document.createElement("canvas");
  canvas.width = w;
  canvas.height = h;
  canvas.getContext("2d").drawImage(img, 0, 0, w, h);
  return canvas.toDataURL("image/jpeg", quality);
}

// Crops+scales like CSS background-size:cover into a canvas of the given
// target aspect ratio (width/height), so the photo fills the target shape
// without stretching.
export function coverCropDataURL(img, targetAspect, maxDim, quality = 0.86) {
  const srcAspect = img.width / img.height;
  let sx, sy, sw, sh;
  if (srcAspect > targetAspect) {
    sh = img.height;
    sw = sh * targetAspect;
    sx = (img.width - sw) / 2;
    sy = 0;
  } else {
    sw = img.width;
    sh = sw / targetAspect;
    sx = 0;
    sy = (img.height - sh) / 2;
  }
  const outW = targetAspect >= 1 ? maxDim : Math.round(maxDim * targetAspect);
  const outH = targetAspect >= 1 ? Math.round(maxDim / targetAspect) : maxDim;
  const canvas = document.createElement("canvas");
  canvas.width = outW;
  canvas.height = outH;
  canvas.getContext("2d").drawImage(img, sx, sy, sw, sh, 0, 0, outW, outH);
  return canvas.toDataURL("image/jpeg", quality);
}

export function averageColorHex(img, sampleSize = 24) {
  const canvas = document.createElement("canvas");
  canvas.width = sampleSize;
  canvas.height = sampleSize;
  const ctx = canvas.getContext("2d");
  ctx.drawImage(img, 0, 0, sampleSize, sampleSize);
  const { data } = ctx.getImageData(0, 0, sampleSize, sampleSize);
  let r = 0, g = 0, b = 0, n = 0;
  for (let i = 0; i < data.length; i += 4) {
    r += data[i];
    g += data[i + 1];
    b += data[i + 2];
    n++;
  }
  r = Math.round(r / n);
  g = Math.round(g / n);
  b = Math.round(b / n);
  return `#${[r, g, b].map((v) => v.toString(16).padStart(2, "0")).join("")}`;
}
