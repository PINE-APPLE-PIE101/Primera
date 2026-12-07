import { afterEach, expect, it, spyOn } from 'bun:test';
import { fireEvent, render, screen } from '@testing-library/react';

import * as actions from '../events/act';
import { gameDataAtom, resetStore, store } from '../events/store';
import { TanyaRelay } from './TanyaRelay';

afterEach(resetStore);

function droid(id: string, name: string, selected: boolean) {
  return {
    id,
    name,
    health: 150,
    maxHealth: 150,
    reachable: true,
    cameraAvailable: true,
    selectable: true,
    canRecover: true,
    selected,
    autonomous: true,
    status: 'hold',
  };
}

for (const selected of [false, true]) {
  it(`keeps both droid controls available with ${selected ? 'group' : 'no'} selection`, () => {
    const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
    try {
      store.set(gameDataAtom, {
        units: [
          droid('assault', 'Штурмовой - 1', selected),
          droid('commander', 'Командирский - 1', selected),
        ],
        stock: [],
        transports: [],
        beacons: [],
        sites: [],
        hostileTargets: [],
        stationCameras: [],
        limit: 10,
        storageLimit: 10,
      });
      render(<TanyaRelay />);
      expect(screen.getAllByText('Штурмовой - 1').length).toBeGreaterThan(1);
      expect(screen.getAllByText('Командирский - 1').length).toBeGreaterThan(1);
      const combatModes = screen.getAllByRole('button', {
        name: 'Боевой режим',
      });
      expect(combatModes).toHaveLength(2);
      fireEvent.click(combatModes[0]);
      expect(sendAct).toHaveBeenLastCalledWith('combat_mode', {
        unit: 'assault',
      });
      fireEvent.click(combatModes[1]);
      expect(sendAct).toHaveBeenLastCalledWith('combat_mode', {
        unit: 'commander',
      });
    } finally {
      sendAct.mockRestore();
    }
  });
}
