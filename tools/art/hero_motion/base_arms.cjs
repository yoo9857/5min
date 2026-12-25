// Shoulder pivot followed by a cut line around the painted attacking arm.
// Coordinates are in the untrimmed body frame, before any mirroring or scaling.
// The counterbalancing hand stays on the body even during a cross-body windup.
const masks = {
  mage: {
    right: [
      [377,361,396,242,392,298,379,322,376,346,387,372,429,381,480,292,473,245],
      [375,388,431,303,405,340,400,356,378,368,377,400,426,428,517,421,511,307],
      [353,432,368,394,355,407,355,436,366,477,430,460,425,405],
    ],
    down_right: [
      [358,372,348,289,356,327,373,344,386,377,433,353,471,249,447,224,394,221],
      [313,410,361,359,335,389,319,416,332,435,435,476,444,363],
      [315,433,353,407,332,414,319,434,318,457,327,470,391,455,386,407],
    ],
    down: [
      [346,365,436,265,411,275,384,272,371,283,360,324,345,353,348,381,360,402,440,390,453,277],
      [350,400,423,334,375,370,353,385,349,411,352,430,398,447,442,414,438,355],
      [345,439,398,390,367,412,348,422,348,446,365,476,409,476,412,408],
    ],
    down_left: [
      [270,419,225,372,262,382,273,408,273,428,255,454,251,474,210,479,195,390],
      [266,397,190,326,205,356,228,371,260,377,289,386,296,399,278,412,231,439,176,466,142,376,146,327],
      [266,428,233,377,256,400,264,411,268,446,254,470,215,474,195,404],
    ],
    left: [
      [232,369,201,242,205,290,218,319,239,333,235,364,207,386,153,386,125,317,124,224],
      [215,387,191,303,188,336,203,366,217,395,191,419,75,433,80,305],
      [241,429,218,389,234,405,243,425,233,463,177,486,179,397],
    ],
    up_left: [
      [273,364,193,241,208,287,221,316,236,331,227,347,261,349,279,404,194,404,133,318,136,242],
      [230,353,146,251,172,281,198,314,204,323,196,339,219,343,238,393,148,387,83,360,77,238],
      [259,410,231,366,239,392,261,409,228,457,179,468,179,373],
    ],
    up: [
      [249,345,179,230,202,294,230,327,220,337,235,338,225,369,247,405,139,380,128,240],
      [220,311,164,191,178,280,197,313,203,332,214,379,90,356,91,188],
      [250,406,220,346,229,389,251,411,214,453,168,449,161,352],
    ],
    up_right: [
      [338,347,408,223,390,286,360,319,374,338,359,339,348,369,352,394,460,360,477,245],
      [371,335,456,240,419,305,390,316,408,328,401,340,389,337,362,390,461,375,502,318,502,237],
      [356,416,393,362,377,395,358,418,387,466,428,458,427,371],
    ],
  },
};

const {loadImage} = require('../../../art/build/motion/node_modules/@napi-rs/canvas');
// A low swing exposes the shirt, cape and belt behind the painted forearm.
// Each patch is sampled from another unmodified pose of the same character:
// source frame number, source rectangle, destination rectangle, outer contour.
const lining = {
  mage: {
    down_left1: [322,260,383,97,76,221,359,110,81,229,365,310,370,317,427,241,432,224,401],
  },
};
const sources = {};
async function preload(id) {
  sources[id] = {};
  for (const [frame] of Object.values(lining[id])) {
    if (!sources[id][frame]) sources[id][frame] = await loadImage('art/sprites/'+id+'_body/frame_'+frame+'.png');
  }
}

function contour(ctx, edge) {
  ctx.beginPath();
  ctx.moveTo(edge[0], edge[1]);
  for (let i = 2; i < edge.length - 2; i += 2) {
    ctx.quadraticCurveTo(edge[i], edge[i+1], (edge[i]+edge[i+2])/2, (edge[i+1]+edge[i+3])/2);
  }
  ctx.lineTo(edge.at(-2), edge.at(-1));
  ctx.closePath();
}

function strip(id, d, index, ctx, _pose) {
  const [x, y, ...edge] = masks[id][d][index];
  ctx.save();
  contour(ctx, edge);
  ctx.globalCompositeOperation = 'destination-out';
  ctx.fillStyle = '#000';
  ctx.fill();
  ctx.globalCompositeOperation = 'source-atop';
  ctx.lineWidth = 7;
  ctx.strokeStyle = '#23131cce';
  const fill = lining[id][d+index];
  if (fill) {
    const [frame, sx, sy, w, h, dx, dy, dw, dh, ...hem] = fill;
    // Restrict both patch and outline to the removed area.
    ctx.clip();
    ctx.globalCompositeOperation = 'destination-over';
    ctx.save();
    contour(ctx, hem);
    ctx.clip();
    ctx.drawImage(sources[id][frame], sx, sy, w, h, dx, dy, dw, dh);
    ctx.restore();
    ctx.globalCompositeOperation = 'source-atop';
  }
  ctx.stroke();
  ctx.restore();
  return [x, y];
}
module.exports = {strip, preload};
