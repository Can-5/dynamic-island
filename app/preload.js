const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('diStats', {
  getStats: () => ipcRenderer.invoke('di:get-stats'),
});
