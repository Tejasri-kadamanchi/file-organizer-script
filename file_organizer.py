#!/usr/bin/env python3
"""
File Organizer Script
Scans a folder and moves files into subfolders organized by file extensions.
Supports dry-run mode, name collision handling, and comprehensive logging.
"""

import os
import json
import shutil
import logging
import argparse
from pathlib import Path
from datetime import datetime
from typing import Dict, List, Tuple
import sys

# Configure logging
LOG_DIR = Path(__file__).parent / "logs"
LOG_DIR.mkdir(exist_ok=True)
LOG_FILE = LOG_DIR / f"file_organizer_{datetime.now().strftime('%Y%m%d_%H%M%S')}.log"

logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler(LOG_FILE),
        logging.StreamHandler()
    ]
)
logger = logging.getLogger(__name__)


class FileOrganizer:
    """Organizes files by extension into subfolders."""

    def __init__(self, config_file: str = None, dry_run: bool = False):
        """
        Initialize the file organizer.
        
        Args:
            config_file: Path to configuration JSON file
            dry_run: If True, only simulate operations without making changes
        """
        self.dry_run = dry_run
        self.config = self._load_config(config_file)
        self.moved_files: List[Dict] = []
        self.skipped_files: List[Dict] = []
        self.collision_resolutions: List[Dict] = []

    def _load_config(self, config_file: str) -> Dict:
        """Load configuration from JSON file or use defaults."""
        default_config = {
            "extensions": {
                "Documents": [".pdf", ".doc", ".docx", ".txt", ".xlsx", ".xls", ".ppt", ".pptx"],
                "Images": [".jpg", ".jpeg", ".png", ".gif", ".bmp", ".svg", ".ico", ".webp"],
                "Videos": [".mp4", ".mkv", ".avi", ".mov", ".flv", ".wmv", ".webm"],
                "Audio": [".mp3", ".wav", ".flac", ".aac", ".ogg", ".wma", ".m4a"],
                "Archives": [".zip", ".rar", ".7z", ".tar", ".gz", ".bz2", ".iso"],
                "Code": [".py", ".js", ".ts", ".java", ".cpp", ".c", ".cs", ".html", ".css", ".json"],
                "Executables": [".exe", ".msi", ".app", ".dmg", ".deb", ".rpm"],
                "Other": []
            },
            "skip_files": [".DS_Store", "thumbs.db"],
            "skip_folders": [".git", ".venv", "node_modules", "__pycache__", ".idea", ".vscode"],
            "handle_duplicates": "rename"  # "skip", "overwrite", or "rename"
        }

        if config_file and Path(config_file).exists():
            try:
                with open(config_file, 'r', encoding='utf-8') as f:
                    user_config = json.load(f)
                default_config.update(user_config)
                logger.info(f"Loaded configuration from {config_file}")
            except Exception as e:
                logger.warning(f"Failed to load config file: {e}. Using defaults.")
        
        return default_config

    def _get_category(self, file_extension: str) -> str:
        """Get the category folder for a file extension."""
        file_extension = file_extension.lower()
        for category, extensions in self.config["extensions"].items():
            if file_extension in [ext.lower() for ext in extensions]:
                return category
        return "Other"

    def _get_unique_filename(self, destination: Path, original_name: str) -> Path:
        """Generate a unique filename if destination exists."""
        if not destination.exists():
            return destination

        stem = destination.stem
        suffix = destination.suffix
        parent = destination.parent
        counter = 1

        while True:
            new_name = f"{stem}_{counter}{suffix}"
            new_path = parent / new_name
            if not new_path.exists():
                logger.info(f"Name collision: {original_name} -> {new_name}")
                self.collision_resolutions.append({
                    "original": original_name,
                    "renamed": new_name,
                    "timestamp": datetime.now().isoformat()
                })
                return new_path
            counter += 1

    def _should_skip_file(self, filename: str) -> bool:
        """Check if file should be skipped."""
        return any(
            filename.lower() == skip.lower() or 
            filename.startswith(skip) 
            for skip in self.config["skip_files"]
        )

    def _should_skip_folder(self, folder_name: str) -> bool:
        """Check if folder should be skipped during recursion."""
        return folder_name.lower() in [f.lower() for f in self.config["skip_folders"]]

    def organize(self, source_dir: str, recursive: bool = False) -> Tuple[int, int]:
        """
        Organize files in the source directory.
        
        Args:
            source_dir: Directory to organize
            recursive: If True, process subdirectories recursively
            
        Returns:
            Tuple of (files_moved, files_skipped)
        """
        source_path = Path(source_dir)
        
        if not source_path.exists():
            logger.error(f"Source directory does not exist: {source_dir}")
            return 0, 0

        if not source_path.is_dir():
            logger.error(f"Source is not a directory: {source_dir}")
            return 0, 0

        logger.info(f"{'[DRY RUN] ' if self.dry_run else ''}Organizing files in: {source_dir}")
        
        files_moved = 0
        files_skipped = 0

        # Get list of items to process
        try:
            items = list(source_path.iterdir())
        except PermissionError:
            logger.error(f"Permission denied accessing: {source_dir}")
            return 0, 0

        for item in items:
            try:
                # Handle subdirectories
                if item.is_dir():
                    if recursive and not self._should_skip_folder(item.name):
                        logger.info(f"Recursing into: {item.name}")
                        moved, skipped = self.organize(str(item), recursive=True)
                        files_moved += moved
                        files_skipped += skipped
                    continue

                # Skip files
                if self._should_skip_file(item.name):
                    logger.debug(f"Skipping file: {item.name}")
                    files_skipped += 1
                    self.skipped_files.append({
                        "file": item.name,
                        "reason": "In skip list",
                        "timestamp": datetime.now().isoformat()
                    })
                    continue

                # Process file
                file_ext = item.suffix or ".no_extension"
                category = self._get_category(file_ext)
                
                # Create category folder
                category_folder = source_path / category
                
                # Handle file move
                if not self.dry_run:
                    category_folder.mkdir(exist_ok=True)
                    
                    destination = category_folder / item.name
                    
                    # Handle duplicates based on config
                    if destination.exists():
                        if self.config["handle_duplicates"] == "skip":
                            logger.warning(f"Skipping duplicate: {item.name}")
                            files_skipped += 1
                            self.skipped_files.append({
                                "file": item.name,
                                "reason": "Duplicate exists",
                                "timestamp": datetime.now().isoformat()
                            })
                            continue
                        elif self.config["handle_duplicates"] == "overwrite":
                            logger.warning(f"Overwriting: {item.name}")
                        elif self.config["handle_duplicates"] == "rename":
                            destination = self._get_unique_filename(destination, item.name)
                    
                    try:
                        shutil.move(str(item), str(destination))
                        logger.info(f"Moved: {item.name} -> {category}/{item.name}")
                    except Exception as e:
                        logger.error(f"Failed to move {item.name}: {e}")
                        files_skipped += 1
                        continue
                else:
                    # Dry run: just log what would happen
                    logger.info(f"[DRY RUN] Would move: {item.name} -> {category}/{item.name}")

                files_moved += 1
                self.moved_files.append({
                    "file": item.name,
                    "extension": file_ext,
                    "category": category,
                    "timestamp": datetime.now().isoformat()
                })

            except PermissionError:
                logger.warning(f"Permission denied for: {item.name}")
                files_skipped += 1
            except Exception as e:
                logger.error(f"Error processing {item.name}: {e}")
                files_skipped += 1

        return files_moved, files_skipped

    def generate_report(self) -> Dict:
        """Generate a summary report of operations."""
        report = {
            "timestamp": datetime.now().isoformat(),
            "dry_run": self.dry_run,
            "files_moved": len(self.moved_files),
            "files_skipped": len(self.skipped_files),
            "collisions_resolved": len(self.collision_resolutions),
            "moved_files": self.moved_files,
            "skipped_files": self.skipped_files,
            "collision_resolutions": self.collision_resolutions
        }
        return report

    def save_report(self, output_file: str = None) -> str:
        """Save detailed report to JSON file."""
        if output_file is None:
            output_file = LOG_DIR / f"report_{datetime.now().strftime('%Y%m%d_%H%M%S')}.json"
        else:
            output_file = Path(output_file)

        report = self.generate_report()
        
        try:
            with open(output_file, 'w', encoding='utf-8') as f:
                json.dump(report, f, indent=2)
            logger.info(f"Report saved to: {output_file}")
            return str(output_file)
        except Exception as e:
            logger.error(f"Failed to save report: {e}")
            return None


def main():
    """Main entry point for the script."""
    parser = argparse.ArgumentParser(
        description="Organize files by extension into subfolders",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Examples:
  python file_organizer.py -p "C:\\Users\\Documents"
  python file_organizer.py -p "C:\\Users\\Downloads" --dry-run
  python file_organizer.py -p "C:\\Users\\Downloads" -c config.json --recursive
        """
    )

    parser.add_argument(
        "-p", "--path",
        required=True,
        help="Path to the directory to organize"
    )
    parser.add_argument(
        "-c", "--config",
        help="Path to configuration JSON file"
    )
    parser.add_argument(
        "-d", "--dry-run",
        action="store_true",
        help="Simulate operations without making changes"
    )
    parser.add_argument(
        "-r", "--recursive",
        action="store_true",
        help="Process subdirectories recursively"
    )
    parser.add_argument(
        "-o", "--output",
        help="Path to save report JSON file"
    )

    args = parser.parse_args()

    try:
        organizer = FileOrganizer(
            config_file=args.config,
            dry_run=args.dry_run
        )

        logger.info("=" * 70)
        logger.info("FILE ORGANIZER STARTED")
        logger.info("=" * 70)
        
        moved, skipped = organizer.organize(args.path, recursive=args.recursive)
        
        logger.info("=" * 70)
        logger.info(f"Summary: {moved} files moved, {skipped} files skipped")
        logger.info("=" * 70)

        # Save report
        report_file = organizer.save_report(args.output)
        
        # Print summary
        report = organizer.generate_report()
        print(f"\n{'=' * 70}")
        print(f"Organization Complete!")
        print(f"{'=' * 70}")
        print(f"Files moved: {report['files_moved']}")
        print(f"Files skipped: {report['files_skipped']}")
        print(f"Collisions handled: {report['collisions_resolved']}")
        print(f"Log file: {LOG_FILE}")
        if report_file:
            print(f"Report file: {report_file}")
        print(f"{'=' * 70}\n")

        return 0

    except Exception as e:
        logger.error(f"Fatal error: {e}", exc_info=True)
        return 1


if __name__ == "__main__":
    sys.exit(main())
