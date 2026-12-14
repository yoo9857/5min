// Angles in degrees clockwise from upright. The contact frame is index 2.
const styles = {
  knight:      {idle: 127, carry: 46, windup: 22, fps: 16, durations: [1.1,0.8,1.2,0.85,1]},
  berserker:   {idle: 46, carry: 51, windup: 22, fps: 13, durations: [1.2,1,0.85,1.35,0.95]},
  lancer:      {idle: 20, carry: 42, windup: 36, fps: 17, durations: [0.85,1.05,1.25,0.9,1]},
  paladin:     {idle: 24, carry: 35, windup: 13, fps: 13, durations: [1.12,1.15,1,1.2,0.9]},
  // Give the short reverse draw six samples at 60 Hz. Keep the cut faster than the other classes.
  assassin:    {idle: 131, carry: 114, windup: 146, fps: 21, durations: [1.1,1,1,0.95,1]},
  priest:      {idle: 22, carry: 31, windup: 16, fps: 15, durations: [1,1.1,1.2,0.9,0.9]},
  warlock:     {idle: 23, carry: 34, windup: 16, fps: 14, durations: [1.05,1.22,1.1,1,0.8]},
  frost_witch: {idle: 28, carry: 43, windup: 18, fps: 17, durations: [1,0.85,1,0.95,0.85]},
  druid:       {idle: 24, carry: 34, windup: 16, fps: 15, durations: [1,0.9,1.2,0.95,1]},
  pyromancer:  {idle: 25, carry: 39, windup: 14, fps: 15, durations: [1,1.15,1.3,0.8,0.85]},
};
module.exports = {styles};
