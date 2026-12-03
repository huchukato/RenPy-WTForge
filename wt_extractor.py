#!/usr/bin/env python3
"""
Ren'Py WTForge - Extractor Module
Gestisce l'estrazione dei file .rpa e la decompilazione dei file .rpyc
"""

import json
import os
import sys
import subprocess
from pathlib import Path


def _python_cmd():
    if getattr(sys, "frozen", False):
        return [sys.executable, "--run-script"]
    return [sys.executable]


class WTExtractor:
    def __init__(self, game_path, output_dir=None):
        """
        Inizializza l'estrattore
        
        Args:
            game_path: Percorso al gioco (.app o cartella)
            output_dir: Directory di output (default: game_path/game)
        """
        self.game_path = Path(game_path)
        self.output_dir = Path(output_dir) if output_dir else self._find_game_dir()
        self.script_dir = Path(__file__).parent
        self.unren_tools = self.script_dir / "UnRen Tools"
        
    def _find_game_dir(self):
        """Trova la directory game del gioco Ren'Py"""
        # Controlla se è un .app (macOS)
        if self.game_path.suffix == '.app':
            game_dir = self.game_path / "Contents" / "Resources" / "autorun" / "game"
            if game_dir.exists():
                return game_dir
        
        # Controlla se è una cartella con directory game
        game_dir = self.game_path / "game"
        if game_dir.exists():
            return game_dir
            
        # Se non trova game, assume che il percorso sia già la directory game
        return self.game_path
    
    def _rpa_marker(self, rpa_file):
        """Restituisce il marker usato per ricordare che un .rpa è stato estratto"""
        return rpa_file.with_suffix('.rpa.extracted')

    def _is_extracted(self, rpa_file):
        """Controlla se un .rpa è già stato estratto in precedenza"""
        return self._rpa_marker(rpa_file).exists()

    def _file_snapshot(self):
        return {str(p.relative_to(self.output_dir))
                for p in self.output_dir.rglob("*") if p.is_file()}

    def _extraction_valid(self, rpa_file):
        """True se il marker e' affidabile: l'archivio non e' stato
        sostituito dopo l'estrazione e i file estratti esistono ancora."""
        marker = self._rpa_marker(rpa_file)
        try:
            if rpa_file.stat().st_mtime > marker.stat().st_mtime:
                return False
            files = json.loads(marker.read_text()).get("files")
        except Exception:
            return False
        if not files:
            return False
        return all((self.output_dir / rel).exists() for rel in files)

    def _mark_extracted(self, rpa_file, files):
        """Crea il marker per un .rpa appena estratto"""
        try:
            self._rpa_marker(rpa_file).write_text(
                json.dumps({"files": sorted(files)}))
        except Exception:
            pass

    def extract_rpa_files(self, progress_callback=None):
        """
        Estrae tutti i file .rpa nella directory game
        
        Args:
            progress_callback: Funzione callback per aggiornare progresso (current, total)
            
        Returns:
            bool: True se estrazione completata con successo
        """
        rpa_files = list(self.output_dir.rglob("*.rpa"))
        
        if not rpa_files:
            print("Nessun file .rpa trovato")
            return True
            
        print(f"Trovati {len(rpa_files)} file .rpa da estrarre")
        
        rpatool_path = self.unren_tools / "rpatool"
        
        for i, rpa_file in enumerate(rpa_files):
            if progress_callback:
                progress_callback(i + 1, len(rpa_files))

            if self._is_extracted(rpa_file):
                if self._extraction_valid(rpa_file):
                    print(f"Già estratto, salto: {rpa_file.name}")
                    try:
                        rpa_file.unlink()
                        print(f"Rimosso .rpa già estratto: {rpa_file.name}")
                    except Exception as e:
                        print(f"Avviso: impossibile rimuovere {rpa_file.name}: {e}")
                    continue
                print(f"Contenuto di {rpa_file.name} mancante o archivio aggiornato: riestraggo")

            print(f"Estrazione di {rpa_file.name}...")

            try:
                before = self._file_snapshot()
                result = subprocess.run(
                    _python_cmd() + [str(rpatool_path), '-x', str(rpa_file), '-o', str(self.output_dir)],
                    capture_output=True,
                    text=True
                )

                if result.returncode != 0:
                    print(f"Errore nell'estrazione di {rpa_file.name}: {result.stderr}")
                    return False

                new_files = self._file_snapshot() - before
            except Exception as e:
                print(f"Errore durante l'estrazione: {e}")
                return False

            try:
                rpa_file.unlink()
                self._mark_extracted(rpa_file, new_files)
                print(f"Estratto e rimosso: {rpa_file.name}")
            except Exception as e:
                print(f"Avviso: impossibile rimuovere {rpa_file.name}: {e}")

        print("Estrazione completata")
        return True
    
    def decompile_rpyc_files(self, progress_callback=None):
        """
        Decompila tutti i file .rpyc nella directory game
        
        Args:
            progress_callback: Funzione callback per aggiornare progresso (current, total)
            
        Returns:
            bool: True se decompilazione completata con successo
        """
        # Trova tutti i file .rpyc
        rpyc_files = []
        for rpyc_file in self.output_dir.rglob("*.rpyc"):
            # Escludi file di sistema
            if not any(x in rpyc_file.name.lower() for x in ['gui', 'screens', 'options', 'images']):
                # Salta se esiste già un .rpy più recente
                rpy_file = rpyc_file.with_suffix('.rpy')
                if rpy_file.exists() and rpy_file.stat().st_mtime >= rpyc_file.stat().st_mtime:
                    continue
                rpyc_files.append(rpyc_file)
        
        if not rpyc_files:
            print("Nessun file .rpyc da decompilare (già presenti)")
            return True
            
        print(f"Trovati {len(rpyc_files)} file .rpyc da decompilare")
        
        # Aggiungi decompiler al Python path
        decompiler_dir = self.unren_tools / "decompiler"
        if str(decompiler_dir) not in sys.path:
            sys.path.insert(0, str(decompiler_dir))
        
        unrpyc_path = self.unren_tools / "unrpyc.py"
        
        # Decomplila in batches per evitare problemi con troppi argomenti
        batch_size = 50
        for i in range(0, len(rpyc_files), batch_size):
            batch = rpyc_files[i:i + batch_size]
            
            if progress_callback:
                progress_callback(i + len(batch), len(rpyc_files))
            
            try:
                result = subprocess.run(
                    _python_cmd() + [str(unrpyc_path), '-c'] + [str(f) for f in batch],
                    capture_output=True,
                    text=True,
                    cwd=str(self.output_dir)
                )
                
                if result.returncode != 0:
                    print(f"Errore nella decompilazione: {result.stderr}")
                    return False
                    
            except Exception as e:
                print(f"Errore durante la decompilazione: {e}")
                return False
                
        print("Decompilazione completata")
        return True
    
    def get_rpy_files(self):
        """
        Restituisce la lista dei file .rpy per l'analisi
        
        Returns:
            list: Lista di Path dei file .rpy
        """
        rpy_files = []
        for rpy_file in self.output_dir.rglob("*.rpy"):
            # Escludi file di sistema e il tool stesso
            if not any(x in rpy_file.name.lower() for x in ['gui', 'screens', 'options', 'images', 'wtmod']):
                rpy_files.append(rpy_file)
        return rpy_files


if __name__ == "__main__":
    # Test del modulo
    import sys
    
    if len(sys.argv) < 2:
        print("Uso: python wt_extractor.py <percorso_gioco>")
        sys.exit(1)
        
    game_path = sys.argv[1]
    extractor = WTExtractor(game_path)
    
    print(f"Directory di output: {extractor.output_dir}")
    
    # Estrazione
    extractor.extract_rpa_files()
    
    # Decompilazione
    extractor.decompile_rpyc_files()
    
    # Lista file .rpy
    rpy_files = extractor.get_rpy_files()
    print(f"\nFile .rpy trovati: {len(rpy_files)}")
    for rpy in rpy_files[:5]:  # Mostra primi 5
        print(f"  - {rpy.name}")
