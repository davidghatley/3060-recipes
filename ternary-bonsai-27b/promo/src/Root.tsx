import React from 'react';
import {Composition, Still} from 'remotion';
import {FPS, FRAMES, TbDark, TbLight} from './Plates';
import {FlagsDark, FlagsLight, PosterDark, PosterLight, ResultsDark, ResultsLight} from './Stills';

export const Root: React.FC = () => (
  <>
    <Composition id="TbLight" component={TbLight} durationInFrames={FRAMES} fps={FPS} width={1920} height={1080} />
    <Composition id="TbDark" component={TbDark} durationInFrames={FRAMES} fps={FPS} width={1920} height={1080} />
    <Composition id="TbLightV" component={TbLight} durationInFrames={FRAMES} fps={FPS} width={1080} height={1920} />
    <Composition id="TbDarkV" component={TbDark} durationInFrames={FRAMES} fps={FPS} width={1080} height={1920} />
    <Still id="ResultsLight" component={ResultsLight} width={1600} height={900} />
    <Still id="ResultsDark" component={ResultsDark} width={1600} height={900} />
    <Still id="FlagsLight" component={FlagsLight} width={1600} height={900} />
    <Still id="FlagsDark" component={FlagsDark} width={1600} height={900} />
    <Still id="PosterLight" component={PosterLight} width={1080} height={1350} />
    <Still id="PosterDark" component={PosterDark} width={1080} height={1350} />
  </>
);
