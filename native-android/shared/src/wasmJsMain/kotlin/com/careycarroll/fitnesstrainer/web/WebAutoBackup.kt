package com.careycarroll.fitnesstrainer.web

import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlin.coroutines.suspendCoroutine
import kotlin.js.JsString

@JsFun("() => typeof window !== 'undefined' && typeof window.showDirectoryPicker === 'function'")
private external fun jsIsDirPickerSupported(): Boolean

@JsFun("""(onDone) => {
  try {
    const req = indexedDB.open('ft_backup_db', 1);
    req.onupgradeneeded = () => {
      if (!req.result.objectStoreNames.contains('handles')) {
        req.result.createObjectStore('handles');
      }
    };
    req.onsuccess = () => {
      const db = req.result;
      const tx = db.transaction('handles', 'readonly');
      const getReq = tx.objectStore('handles').get('auto_backup_dir');
      getReq.onsuccess = () => onDone(getReq.result ? (getReq.result.name || 'Selected Folder') : '');
      getReq.onerror = () => onDone('');
    };
    req.onerror = () => onDone('');
  } catch (e) {
    onDone('');
  }
}""")
private external fun jsLoadSavedFolderName(onDone: (JsString) -> Unit)

@JsFun("""(onOk, onErr) => {
  (async () => {
    const handle = await window.showDirectoryPicker({ mode: 'readwrite' });
    await new Promise((resolve, reject) => {
      const req = indexedDB.open('ft_backup_db', 1);
      req.onupgradeneeded = () => {
        if (!req.result.objectStoreNames.contains('handles')) {
          req.result.createObjectStore('handles');
        }
      };
      req.onsuccess = () => {
        const tx = req.result.transaction('handles', 'readwrite');
        tx.objectStore('handles').put(handle, 'auto_backup_dir');
        tx.oncomplete = () => resolve();
        tx.onerror = () => reject(tx.error);
      };
      req.onerror = () => reject(req.error);
    });
    onOk(handle.name || 'Selected Folder');
  })().catch((e) => onErr(String(e && e.message ? e.message : e)));
}""")
private external fun jsPickAndSaveFolder(onOk: (JsString) -> Unit, onErr: (JsString) -> Unit)

@JsFun("""(filename, content, requestPerm, onOk, onErr) => {
  (async () => {
    const handle = await new Promise((resolve, reject) => {
      const req = indexedDB.open('ft_backup_db', 1);
      req.onupgradeneeded = () => {
        if (!req.result.objectStoreNames.contains('handles')) {
          req.result.createObjectStore('handles');
        }
      };
      req.onsuccess = () => {
        const tx = req.result.transaction('handles', 'readonly');
        const g = tx.objectStore('handles').get('auto_backup_dir');
        g.onsuccess = () => resolve(g.result || null);
        g.onerror = () => reject(g.error);
      };
      req.onerror = () => reject(req.error);
    });
    if (!handle) throw new Error('No auto-backup folder selected');
    let perm = await handle.queryPermission({ mode: 'readwrite' });
    if (perm !== 'granted' && requestPerm) {
      perm = await handle.requestPermission({ mode: 'readwrite' });
    }
    if (perm !== 'granted') {
      throw new Error('Folder permission needed — tap Backup Now or re-select folder');
    }
    const fileHandle = await handle.getFileHandle(filename, { create: true });
    const writable = await fileHandle.createWritable();
    await writable.write(content);
    await writable.close();
    onOk(handle.name || 'Selected Folder');
  })().catch((e) => onErr(String(e && e.message ? e.message : e)));
}""")
private external fun jsWriteBackupToFolder(
    filename: String,
    content: String,
    requestPerm: Boolean,
    onOk: (JsString) -> Unit,
    onErr: (JsString) -> Unit
)

object WebAutoBackup {
    const val DEFAULT_FILENAME = "fitness-trainer-backup.json"

    fun isSupported(): Boolean = jsIsDirPickerSupported()

    suspend fun loadFolderName(): String? = suspendCoroutine { cont ->
        jsLoadSavedFolderName { name ->
            val clean = name.toString().trim()
            cont.resume(clean.ifEmpty { null })
        }
    }

    suspend fun pickFolder(): String = suspendCoroutine { cont ->
        jsPickAndSaveFolder(
            onOk = { name -> cont.resume(name.toString()) },
            onErr = { err -> cont.resumeWithException(RuntimeException(err.toString())) }
        )
    }

    suspend fun writeBackup(
        content: String,
        requestPermissionIfNeeded: Boolean,
        filename: String = DEFAULT_FILENAME
    ): String = suspendCoroutine { cont ->
        jsWriteBackupToFolder(
            filename = filename,
            content = content,
            requestPerm = requestPermissionIfNeeded,
            onOk = { folder -> cont.resume(folder.toString()) },
            onErr = { err -> cont.resumeWithException(RuntimeException(err.toString())) }
        )
    }
}
