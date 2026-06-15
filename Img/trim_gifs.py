import os
# Updated import for MoviePy v2.0+ compatibility
from moviepy.video.io.VideoFileClip import VideoFileClip

def trim_gifs_in_folder(folder_path=".", max_duration=10.0):
    """
    Scans a folder for GIF files and trims any that are longer than max_duration
    down to exactly max_duration seconds.
    """
    # Ensure the folder path exists
    if not os.path.exists(folder_path):
        print(f"Error: The folder '{folder_path}' does not exist.")
        return

    # Create an output directory for the trimmed GIFs so we don't overwrite originals
    output_folder = os.path.join(folder_path, "trimmed_gifs")
    os.makedirs(output_folder, exist_ok=True)

    # List all files in the directory
    files = os.listdir(folder_path)
    gif_files = [f for f in files if f.lower().endswith('.gif')]

    if not gif_files:
        print("No GIF files found in the specified directory.")
        return

    print(f"Found {len(gif_files)} GIF(s). Processing...")

    for gif_name in gif_files:
        input_path = os.path.join(folder_path, gif_name)
        output_path = os.path.join(output_folder, gif_name)
        
        try:
            # Load the GIF as a video clip
            with VideoFileClip(input_path) as clip:
                print(f"\nAnalyzing: {gif_name} (Duration: {clip.duration}s)")
                
                # Check if the GIF actually needs trimming
                if clip.duration > max_duration:
                    print(f"-> Trimming '{gif_name}' to {max_duration} seconds...")
                    
                    # Cut the clip using the v2.0 method: .subclipped()
                    trimmed_clip = clip.subclipped(0, max_duration)
                    
                    # Write the result back as a GIF (removed legacy 'program' argument)
                    trimmed_clip.write_gif(output_path)
                    print(f"-> Saved to: {output_path}")
                else:
                    print(f"-> Skipping '{gif_name}' (Already under {max_duration}s).")
                    
        except Exception as e:
            print(f"An error occurred while processing {gif_name}: {e}")

if __name__ == "__main__":
    # Looks in the current folder where the script is executed
    target_directory = "." 
    
    trim_gifs_in_folder(target_directory, max_duration=10.0)