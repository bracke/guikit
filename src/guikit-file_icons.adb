with Ada.Characters.Handling;

package body Guikit.File_Icons is

   function Id (Kind : Icon_Kind) return String is
     (case Kind is
         when Folder           => "folder",
         when Folder_Empty     => "folder-empty",
         when Text             => "text",
         when Image            => "image",
         when Executable       => "executable",
         when Link             => "link",
         when Ada_Source       => "ada",
         when Markdown         => "markdown",
         when Archive          => "archive",
         when Audio            => "audio",
         when Video            => "video",
         when Pdf              => "pdf",
         when Document         => "document",
         when Spreadsheet      => "spreadsheet",
         when Code             => "code",
         when Software_Package => "package",
         when Email            => "email",
         when Presentation     => "presentation",
         when Settings         => "settings",
         when Ebook            => "ebook",
         when Font             => "font",
         when Model            => "model",
         when Unknown          => "unknown");

   function Definition
     (Icon_Id       : String;
      High_Contrast : Boolean := False;
      Producer      : String := "")
      return String
   is
      LF : constant String := [1 => ASCII.LF];

      --  A page's folded corner.
      Corner_Role : constant String := (if High_Contrast then "border" else "muted");

      --  One line of the definition.
      function L (Line : String) return String is (Line & LF);

      function Header (Grid : String) return String is
        (L (Producer & Guikit.Draw.Icon_Format_Name) & L ("name=" & Icon_Id) & L ("grid=" & Grid));

      --  A page on the 32-unit grid with a folded top-right corner (a
      --  triangle). The filetype's glyph is painted over it.
      function Page (Glyph : String) return String is
        (Header ("32")
         & L ("rect=5,0,13,32,base")
         & L ("rect=18,7,9,25,base")
         & L ("tri=18,0,27,7,18,7," & Corner_Role)
         & Glyph);

      --  The page on a grid twice as fine.
      function Fine_Page (Glyph : String) return String is
        (Header ("64")
         & L ("rect=10,0,26,64,base")
         & L ("rect=36,14,18,50,base")
         & L ("tri=36,0,54,14,36,14," & Corner_Role)
         & Glyph);
   begin
      if Icon_Id = "folder" then
         --  A back panel (accent), a sheet of paper (border) and the front (base).
         return Header ("128")
           & L ("rect=8,12,44,20,accent")
           & L ("rect=0,20,8,40,accent")
           & L ("rect=8,32,44,28,accent")
           & L ("rect=52,26,66,34,accent")
           & L ("rect=118,36,10,24,accent")
           & L ("rect=16,32,96,4,border")
           & L ("rect=12,36,104,24,border")
           & L ("rect=10,50,108,70,base")
           & L ("rect=0,60,10,50,base")
           & L ("rect=118,60,10,50,base")
           & L ("tri=52,12,63,26,52,26,accent")
           & L ("tri=8,20,8,12,4,13,accent")
           & L ("tri=8,20,4,13,1,16,accent")
           & L ("tri=8,20,1,16,0,20,accent")
           & L ("tri=118,36,118,26,123,27,accent")
           & L ("tri=118,36,123,27,127,31,accent")
           & L ("tri=118,36,127,31,128,36,accent")
           & L ("tri=16,36,16,32,13,33,border")
           & L ("tri=16,36,13,33,12,36,border")
           & L ("tri=112,36,112,32,115,33,border")
           & L ("tri=112,36,115,33,116,36,border")
           & L ("tri=10,60,10,50,5,51,base")
           & L ("tri=10,60,5,51,1,55,base")
           & L ("tri=10,60,1,55,0,60,base")
           & L ("tri=118,60,118,50,123,51,base")
           & L ("tri=118,60,123,51,127,55,base")
           & L ("tri=118,60,127,55,128,60,base")
           & L ("tri=10,110,10,120,5,119,base")
           & L ("tri=10,110,5,119,1,115,base")
           & L ("tri=10,110,1,115,0,110,base")
           & L ("tri=118,110,118,120,123,119,base")
           & L ("tri=118,110,123,119,127,115,base")
           & L ("tri=118,110,127,115,128,110,base");
      elsif Icon_Id = "folder-empty" then
         --  The folder's outline, with nothing inside.
         return Header ("128")
           & L ("rect=8,12,38,12,base")
           & L ("rect=0,20,12,90,base")
           & L ("rect=64,28,54,12,base")
           & L ("rect=116,38,12,72,base")
           & L ("rect=10,108,108,12,base")
           & L ("tri=46,12,52,12,46,24,base")
           & L ("tri=52,12,64,28,58,40,base")
           & L ("tri=52,12,58,40,46,24,base")
           & L ("tri=64,28,64,40,58,40,base")
           & L ("tri=8,20,8,12,4,13,base")
           & L ("tri=8,20,4,13,1,16,base")
           & L ("tri=8,20,1,16,0,20,base")
           & L ("tri=118,38,118,28,123,29,base")
           & L ("tri=118,38,123,29,127,33,base")
           & L ("tri=118,38,127,33,128,38,base")
           & L ("tri=10,110,10,120,5,119,base")
           & L ("tri=10,110,5,119,1,115,base")
           & L ("tri=10,110,1,115,0,110,base")
           & L ("tri=118,110,118,120,123,119,base")
           & L ("tri=118,110,123,119,127,115,base")
           & L ("tri=118,110,127,115,128,110,base");
      elsif Icon_Id = "text" then
         return Header ("64")
           & L ("rect=10,0,27,64,base")
           & L ("rect=37,15,17,49,base")
           & L ("tri=37,0,54,15,37,15," & Corner_Role)
           & L ("rect=17,25,30,3,border")
           & L ("rect=17,34,30,4,border")
           & L ("rect=17,44,30,4,border")
           & L ("rect=17,54,20,4,border");
      elsif Icon_Id = "image" then
         return Page
           (L ("rect=7,12,18,16,accent")
            & L ("rect=10,15,4,3,base")
            & L ("tri=7,28,16,16,21,28,border")
            & L ("tri=15,28,21,21,25,28,border"));
      elsif Icon_Id = "executable" then
         return Page
           (L ("tri=11,8,11,24,23,16,accent"));
      elsif Icon_Id = "link" then
         return Page
           (L ("tri=12,25,15,25,22,12,accent")
            & L ("tri=15,25,22,12,22,15,accent")
            & L ("tri=15,10,25,10,25,20,accent"));
      elsif Icon_Id = "unknown" then
         --  A blank page: nothing is known of it, and nothing is claimed.
         return Page ("");
      elsif Icon_Id = "ada" then
         return Page
           (L ("tri=15,11,17,11,10,30,accent")
            & L ("tri=15,11,10,30,12,30,accent")
            & L ("tri=15,11,17,11,22,30,accent")
            & L ("tri=17,11,22,30,20,30,accent")
            & L ("rect=12,22,8,3,border"));
      elsif Icon_Id = "markdown" then
         return Page
           (L ("rect=9,11,2,11,border")
            & L ("rect=21,11,2,11,border")
            & L ("tri=10,11,22,11,16,18,border")
            & L ("rect=15,22,2,4,accent")
            & L ("tri=12,25,20,25,16,30,accent"));
      elsif Icon_Id = "archive" then
         return Page
           (L ("rect=14,9,2,2,border")
            & L ("rect=16,11,2,2,border")
            & L ("rect=14,13,2,2,border")
            & L ("rect=16,15,2,2,border")
            & L ("rect=14,17,2,2,border")
            & L ("rect=12,20,8,8,accent")
            & L ("rect=15,22,2,4,base"));
      elsif Icon_Id = "audio" then
         return Page
           (L ("rect=18,11,2,14,accent")
            & L ("rect=18,11,6,3,accent")
            & L ("rect=12,22,8,6,accent"));
      elsif Icon_Id = "video" then
         return Page
           (L ("rect=8,12,16,15,accent")
            & L ("tri=13,15,13,24,21,19,base"));
      elsif Icon_Id = "pdf" then
         return Page
           (L ("rect=8,12,16,8,accent")
            & L ("rect=9,23,14,2,border")
            & L ("rect=9,27,9,2,border"));
      elsif Icon_Id = "document" then
         return Page
           (L ("rect=9,11,14,4,accent")
            & L ("rect=9,18,14,2,border")
            & L ("rect=9,22,14,2,border")
            & L ("rect=9,26,9,2,border"));
      elsif Icon_Id = "spreadsheet" then
         return Page
           (L ("rect=8,11,16,17,border")
            & L ("rect=9,12,6,4,accent")
            & L ("rect=16,12,7,4,accent")
            & L ("rect=9,17,6,4,base")
            & L ("rect=16,17,7,4,base")
            & L ("rect=9,22,6,5,base")
            & L ("rect=16,22,7,5,base"));
      elsif Icon_Id = "code" then
         return Fine_Page
           (L ("tri=23,26,28,29,19,39,border")
            & L ("tri=23,26,19,39,13,39,border")
            & L ("tri=13,39,19,39,28,49,border")
            & L ("tri=13,39,28,49,23,52,border")
            & L ("tri=41,26,36,29,45,39,border")
            & L ("tri=41,26,45,39,51,39,border")
            & L ("tri=51,39,45,39,36,49,border")
            & L ("tri=51,39,36,49,41,52,border")
            & L ("tri=33,23,38,23,31,55,accent")
            & L ("tri=33,23,31,55,26,55,accent"));
      elsif Icon_Id = "package" then
         return Fine_Page
           (L ("rect=14,22,36,9,accent")
            & L ("rect=16,33,32,22,accent")
            & L ("rect=29,22,6,17,base")
            & L ("rect=29,31,6,2,base"));
      elsif Icon_Id = "email" then
         return Fine_Page
           (L ("rect=14,25,36,26,accent")
            & L ("tri=14,25,18,25,32,38,border")
            & L ("tri=14,25,32,38,32,42,border")
            & L ("tri=50,25,46,25,32,38,border")
            & L ("tri=50,25,32,38,32,42,border"));
      elsif Icon_Id = "presentation" then
         return Fine_Page
           (L ("rect=12,20,40,3,border")
            & L ("rect=14,23,36,23,accent")
            & L ("rect=20,36,5,7,base")
            & L ("rect=29,31,5,12,base")
            & L ("rect=38,27,5,16,base")
            & L ("rect=30,46,4,7,border")
            & L ("rect=21,53,22,3,border"));
      elsif Icon_Id = "settings" then
         return Fine_Page
           (L ("rect=15,25,34,3,border")
            & L ("rect=15,38,34,3,border")
            & L ("rect=15,51,34,3,border")
            & L ("rect=36,22,6,9,accent")
            & L ("rect=21,35,6,9,accent")
            & L ("rect=33,48,6,9,accent"));
      elsif Icon_Id = "ebook" then
         return Fine_Page
           (L ("rect=17,20,30,37,accent")
            & L ("rect=21,20,2,37,border")
            & L ("rect=28,27,14,3,base")
            & L ("rect=28,33,9,3,base")
            & L ("rect=23,51,24,3,base"));
      elsif Icon_Id = "font" then
         return Fine_Page
           (L ("rect=16,21,32,6,border")
            & L ("rect=16,21,4,12,border")
            & L ("rect=44,21,4,12,border")
            & L ("rect=29,21,6,30,border")
            & L ("rect=24,47,16,4,border")
            & L ("rect=16,55,32,3,accent"));
      elsif Icon_Id = "model" then
         return Fine_Page
           (L ("tri=32,20,49,29,32,38,accent")
            & L ("tri=32,20,32,38,15,29,accent")
            & L ("tri=15,31,31,40,31,58,accent")
            & L ("tri=15,31,31,58,15,49,accent")
            & L ("tri=49,31,33,40,33,58,accent")
            & L ("tri=49,31,33,58,49,49,accent"));
      else
         return "";
      end if;
   end Definition;

   function Kind_Of_Name
     (Name         : String;
      Is_Directory : Boolean := False)
      return Icon_Kind
   is
      Dot : Natural := 0;
   begin
      if Is_Directory then
         return Folder;
      end if;
      for Index in reverse Name'Range loop
         exit when Name (Index) in '/' | '\';
         if Name (Index) = '.' then
            Dot := Index;
            exit;
         end if;
      end loop;
      if Dot = 0 or else Dot = Name'Last then
         return Unknown;
      end if;

      declare
         Ext : constant String := Ada.Characters.Handling.To_Lower (Name (Dot + 1 .. Name'Last));
      begin
         if Ext in "txt" | "log" | "tex" | "rst" | "srt" then
            return Text;
         elsif Ext in "ini" | "cfg" | "conf" | "toml" | "yaml" | "yml" | "json" | "xml" then
            return Settings;
         elsif Ext in "html" | "htm" | "css" | "js" | "mjs" | "ts" | "tsx" | "jsx" | "c" | "h" | "cc" | "cpp" | "cxx"
                    | "hpp" | "cs" | "py" | "rb" | "php" | "pl" | "lua" | "rs" | "go" | "java" | "kt" | "swift" | "sql"
                    | "sh" | "bash" | "bat" | "ps1" | "gpr"
         then
            return Code;
         elsif Ext in "ads" | "adb" | "ada" then
            return Ada_Source;
         elsif Ext in "md" | "markdown" then
            return Markdown;
         elsif Ext in "png" | "jpg" | "jpeg" | "gif" | "bmp" | "webp" | "tif" | "tiff" | "svg" | "ico"
                    | "xpm" | "ppm" | "pgm" | "pbm" | "heic" | "avif"
         then
            return Image;
         elsif Ext in "zip" | "7z" | "tar" | "gz" | "tgz" | "bz2" | "tbz2" | "xz" | "txz" | "zst" | "rar"
                    | "jar" | "cab" | "iso" | "dmg"
         then
            return Archive;
         elsif Ext in "deb" | "rpm" | "appimage" | "flatpak" | "snap" | "apk" | "msi" then
            return Software_Package;
         elsif Ext in "eml" | "msg" | "mbox" then
            return Email;
         elsif Ext in "ppt" | "pptx" | "odp" then
            return Presentation;
         elsif Ext in "epub" | "mobi" | "azw3" | "cbz" | "cbr" | "cb7" then
            return Ebook;
         elsif Ext in "ttf" | "otf" | "ttc" | "woff" | "woff2" then
            return Font;
         elsif Ext in "stl" | "obj" | "glb" | "gltf" | "3mf" | "step" | "stp" | "blend" | "fcstd" then
            return Model;
         elsif Ext in "mp3" | "wav" | "flac" | "ogg" | "oga" | "opus" | "m4a" | "aac" | "wma" | "mid" | "midi" then
            return Audio;
         elsif Ext in "mp4" | "mkv" | "webm" | "avi" | "mov" | "wmv" | "m4v" | "mpg" | "mpeg" | "flv" then
            return Video;
         elsif Ext = "pdf" then
            return Pdf;
         elsif Ext in "doc" | "docx" | "odt" | "rtf" | "pages" then
            return Document;
         elsif Ext in "xls" | "xlsx" | "ods" | "csv" | "tsv" | "numbers" then
            return Spreadsheet;
         elsif Ext in "exe" | "com" | "bin" | "run" then
            return Executable;
         elsif Ext in "lnk" | "url" | "desktop" then
            return Link;
         else
            return Unknown;
         end if;
      end;
   end Kind_Of_Name;

   procedure Draw
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Triangles   : in out Guikit.Draw.Triangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      Kind        : Icon_Kind;
      X           : Natural;
      Y           : Natural;
      Size        : Natural;
      Behind      : Guikit.Draw.Render_Color := Guikit.Draw.Pane_Color)
   is
      use Guikit.Draw;

      Asset : constant Icon_Asset := Parse_Icon_Asset (Definition (Id (Kind)));

      Is_Folder : constant Boolean := Kind in Folder | Folder_Empty;

      function Color_Of (Role : Icon_Asset_Color_Role) return Render_Color is
        (case Role is
            when Icon_Asset_Base   => (if Is_Folder then Icon_Folder_Color else Icon_Document_Color),
            when Icon_Asset_Accent =>
              (case Kind is
                  when Folder | Folder_Empty   => Icon_Folder_Back_Color,
                  when Archive                 => Accent_Yellow_Color,
                  when Audio                   => Accent_Purple_Color,
                  when Video | Pdf             => Accent_Red_Color,
                  when Spreadsheet             => Accent_Green_Color,
                  when Executable | Ada_Source => Icon_Program_Color,
                  when Software_Package        => Accent_Yellow_Color,
                  when Presentation            => Accent_Red_Color,
                  when Model                   => Accent_Purple_Color,
                  when Code | Email | Settings | Ebook | Font => Accent_Blue_Color,
                  when others                  => Selection_Color),
            --  What is drawn on a page is cut out of it in the colour behind.
            when Icon_Asset_Border =>
              (if Is_Folder then Icon_Folder_Paper_Color
               elsif Kind in Image | Link then Border_Color
               else Behind),
            when Icon_Asset_Muted  => Muted_Text_Color);

      --  A grid coordinate on the frame, on the nearest whole pixel: rounded
      --  down, a frame's right and bottom sides came out thicker than its
      --  left and top ones.
      function PX (G : Natural) return Natural is (X + (2 * G * Size / Asset.Grid + 1) / 2);
      function PY (G : Natural) return Natural is (Y + (2 * G * Size / Asset.Grid + 1) / 2);
   begin
      if not Asset.Valid or else Size = 0 or else Size > 4096
        or else X > Clip_Width or else Y > Clip_Height
        or else X + Size > Clip_Width or else Y + Size > Clip_Height
      then
         return;
      end if;

      for Rect of Asset.Rectangles loop
         declare
            Left   : constant Natural := PX (Rect.Grid_X);
            Top    : constant Natural := PY (Rect.Grid_Y);
            Right  : constant Natural := PX (Rect.Grid_X + Rect.Grid_W);
            Bottom : constant Natural := PY (Rect.Grid_Y + Rect.Grid_H);
         begin
            Rectangles.Append
              (Rectangle_Command'
                 (X      => Left,
                  Y      => Top,
                  Width  => (if Right > Left then Right - Left else 1),
                  Height => (if Bottom > Top then Bottom - Top else 1),
                  Color  => Color_Of (Rect.Role)));
         end;
      end loop;

      for Tri of Asset.Triangles loop
         Triangles.Append
           (Triangle_Command'
              (X1 => Float (PX (Tri.X1)), Y1 => Float (PY (Tri.Y1)),
               X2 => Float (PX (Tri.X2)), Y2 => Float (PY (Tri.Y2)),
               X3 => Float (PX (Tri.X3)), Y3 => Float (PY (Tri.Y3)),
               Color => Color_Of (Tri.Role)));
      end loop;
   end Draw;

end Guikit.File_Icons;
