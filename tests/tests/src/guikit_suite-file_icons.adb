with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Guikit.Draw;
with Guikit.File_Icons;
with Guikit.Glyph_Icons;

--  Every icon has a definition that parses, a name gives the icon of its
--  kind, and Draw paints the icon inside its square in its kind's colours.
package body Guikit_Suite.File_Icons is

   use AUnit.Assertions;
   package FI renames Guikit.File_Icons;
   use type FI.Icon_Kind;
   use type Guikit.Draw.Render_Color;

   type Icons_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Icons_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Icons_Test_Case);

   procedure Test_Definitions (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Kind_Of_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Draw (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Glyphs (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Icons_Test_Case) return AUnit.Message_String is
     (AUnit.Format ("guikit file icons"));

   overriding procedure Register_Tests (T : in out Icons_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Definitions'Access, "every icon has a definition that parses");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Kind_Of_Name'Access, "a file's name gives the icon of its kind");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Draw'Access, "an icon is drawn inside its square, in its kind's colours");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Glyphs'Access, "every toolbar glyph has a definition and is drawn inside its square");
   end Register_Tests;

   procedure Test_Definitions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      for Kind in FI.Icon_Kind loop
         declare
            Text : constant String := FI.Definition (FI.Id (Kind));
         begin
            Assert (Guikit.Draw.Parse_Icon_Asset (Text).Valid, FI.Id (Kind) & " has a valid definition");
            Assert (Guikit.Draw.Parse_Icon_Asset (FI.Definition (FI.Id (Kind), High_Contrast => True)).Valid,
                    FI.Id (Kind) & " has a valid high-contrast definition");
         end;
      end loop;
      Assert (FI.Definition ("folder", Producer => "files-") (1 .. 13) = "files-icon-v1",
              "a producer's prefix stands before the format's name");
      Assert (FI.Definition ("no-such-icon") = "", "an unknown identifier has no definition");
   end Test_Definitions;

   procedure Test_Kind_Of_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (FI.Kind_Of_Name ("Documents", Is_Directory => True) = FI.Folder, "a folder");
      Assert (FI.Kind_Of_Name ("a.dir/backup.ZIP") = FI.Archive, "an archive, whatever its case");
      Assert (FI.Kind_Of_Name ("song.mp3") = FI.Audio, "sound");
      Assert (FI.Kind_Of_Name ("bought.m4p") = FI.Audio, "sound bought from a store");
      Assert (FI.Kind_Of_Name ("old.3g2") = FI.Video, "a phone's film");
      Assert (FI.Kind_Of_Name ("plan.VSDX") = FI.Drawing, "a Visio drawing");
      Assert (FI.Kind_Of_Name ("main.mm") = FI.Code, "Objective-C");
      Assert (FI.Kind_Of_Name ("list.m3u8") = FI.Audio, "a playlist");
      Assert (FI.Kind_Of_Name ("linux.torrent") = FI.Link, "a torrent");
      Assert (FI.Kind_Of_Name ("film.mkv") = FI.Video, "film");
      Assert (FI.Kind_Of_Name ("paper.pdf") = FI.Pdf, "a PDF");
      Assert (FI.Kind_Of_Name ("sums.xlsx") = FI.Spreadsheet, "a spreadsheet");
      Assert (FI.Kind_Of_Name ("letter.docx") = FI.Document, "a document");
      Assert (FI.Kind_Of_Name ("photo.jpeg") = FI.Image, "a picture");
      Assert (FI.Kind_Of_Name ("main.adb") = FI.Ada_Source, "Ada source");
      Assert (FI.Kind_Of_Name ("notes.txt") = FI.Text, "text");
      Assert (FI.Kind_Of_Name ("main.py") = FI.Code, "a program's source");
      Assert (FI.Kind_Of_Name ("tool.deb") = FI.Software_Package, "software to install");
      Assert (FI.Kind_Of_Name ("offer.eml") = FI.Email, "mail");
      Assert (FI.Kind_Of_Name ("talk.odp") = FI.Presentation, "slides");
      Assert (FI.Kind_Of_Name ("alire.toml") = FI.Settings, "settings");
      Assert (FI.Kind_Of_Name ("novel.epub") = FI.Ebook, "a book");
      Assert (FI.Kind_Of_Name ("serif.otf") = FI.Font, "a font");
      Assert (FI.Kind_Of_Name ("part.stl") = FI.Model, "a model");
      Assert (FI.Kind_Of_Name ("llama.gguf") = FI.Ai_Model, "a trained model");
      Assert (FI.Kind_Of_Name ("train.npy") = FI.Database, "a data set");
      Assert (FI.Kind_Of_Name ("index.xhtml") = FI.Web_Page, "a web page");
      Assert (FI.Kind_Of_Name ("site.scss") = FI.Style_Sheet, "a style sheet");
      Assert (FI.Kind_Of_Name ("logo.svg") = FI.Vector_Image, "a drawing of shapes");
      Assert (FI.Kind_Of_Name ("system.iso") = FI.Disk_Image, "a disk image");
      Assert (FI.Kind_Of_Name ("mail.sqlite") = FI.Database, "a database");
      Assert (FI.Kind_Of_Name ("server.crt") = FI.Certificate, "a certificate");
      Assert (FI.Kind_Of_Name ("trips.ics") = FI.Calendar, "a calendar");
      Assert (FI.Kind_Of_Name ("friends.vcf") = FI.Contact, "contacts");
      Assert (FI.Kind_Of_Name ("film.srt") = FI.Subtitles, "subtitles");
      Assert (FI.Kind_Of_Name ("libz.so") = FI.Library, "a library");
      Assert (FI.Kind_Of_Name ("house.dwg") = FI.Drawing, "a technical drawing");
      Assert (FI.Kind_Of_Name ("README") = FI.Unknown, "a name with no extension says nothing");
      Assert (FI.Kind_Of_Name ("v1.2/README") = FI.Unknown, "a dot in a folder's name is not an extension");
      Assert (FI.Kind_Of_Name ("odd.") = FI.Unknown, "nor is a trailing dot");
   end Test_Kind_Of_Name;

   procedure Test_Draw (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Tris  : Guikit.Draw.Triangle_Command_Vectors.Vector;
      Seen_Yellow : Boolean := False;
   begin
      FI.Draw (Rects, Tris, 200, 200, FI.Archive, 10, 20, 32);
      Assert (not Rects.Is_Empty and then not Tris.Is_Empty, "a page is rectangles and its folded corner");
      for R of Rects loop
         Assert (R.X >= 10 and then R.Y >= 20 and then R.X + R.Width <= 42 and then R.Y + R.Height <= 52,
                 "every rectangle lies inside the icon's square");
         Seen_Yellow := Seen_Yellow or else R.Color = Guikit.Draw.Accent_Yellow_Color;
      end loop;
      Assert (Seen_Yellow, "an archive's sign is yellow");
      Assert (Rects.First_Element.Color = Guikit.Draw.Icon_Document_Color, "its page is the document colour");

      Rects.Clear;
      Tris.Clear;
      FI.Draw (Rects, Tris, 200, 200, FI.Folder, 0, 0, 32);
      Assert (Rects.First_Element.Color = Guikit.Draw.Icon_Folder_Back_Color, "a folder's back panel is drawn first");
      Assert ((for some R of Rects => R.Color = Guikit.Draw.Icon_Folder_Paper_Color), "a sheet of paper stands in it");
      Assert (Rects.Last_Element.Color = Guikit.Draw.Icon_Folder_Color, "its front is the folder colour, over both");

      Rects.Clear;
      Tris.Clear;
      FI.Draw (Rects, Tris, 200, 200, FI.Folder_Empty, 0, 0, 20);
      Assert ((for all R of Rects => R.Color = Guikit.Draw.Icon_Folder_Color)
              and then (for all Tri of Tris => Tri.Color = Guikit.Draw.Icon_Folder_Color),
              "an empty folder is an outline in the folder colour alone");
      Assert ((for some R of Rects => R.X = 0 and then R.Width = 2)
              and then (for some R of Rects => R.X = 18 and then R.Width = 2),
              "its two sides are equally thick at the size of a row");

      Rects.Clear;
      Tris.Clear;
      FI.Draw (Rects, Tris, 200, 200, FI.Style_Sheet, 0, 0, 32);
      Assert ((for some R of Rects => R.Color = Guikit.Draw.Accent_Purple_Color)
              and then (for some R of Rects => R.Color = Guikit.Draw.Accent_Yellow_Color),
              "a style sheet's swatches are of two colours");

      Rects.Clear;
      Tris.Clear;
      FI.Draw (Rects, Tris, 200, 200, FI.Folder, 190, 0, 32);
      Assert (Rects.Is_Empty and then Tris.Is_Empty, "an icon that would leave the frame is not drawn");
   end Test_Draw;

   procedure Test_Glyphs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package GI renames Guikit.Glyph_Icons;
      Tris : Guikit.Draw.Triangle_Command_Vectors.Vector;
   begin
      for Kind in GI.Glyph_Kind loop
         Assert (Guikit.Draw.Parse_Icon_Asset (GI.Definition (GI.Id (Kind))).Valid,
                 GI.Id (Kind) & " has a valid definition");
         Tris.Clear;
         GI.Draw (Tris, 100, 100, Kind, 10, 20, 28, Guikit.Draw.Muted_Text_Color);
         Assert (not Tris.Is_Empty, GI.Id (Kind) & " draws something");
         for Tri of Tris loop
            Assert (Tri.Color = Guikit.Draw.Muted_Text_Color, GI.Id (Kind) & " is drawn in the colour given");
            Assert (Float'Min (Tri.X1, Float'Min (Tri.X2, Tri.X3)) >= 10.0
                    and then Float'Max (Tri.X1, Float'Max (Tri.X2, Tri.X3)) <= 38.0
                    and then Float'Min (Tri.Y1, Float'Min (Tri.Y2, Tri.Y3)) >= 20.0
                    and then Float'Max (Tri.Y1, Float'Max (Tri.Y2, Tri.Y3)) <= 48.0,
                    GI.Id (Kind) & " lies inside its square");
         end loop;
      end loop;
      Assert (GI.Definition ("toolbar-back", Producer => "files-") (1 .. 13) = "files-icon-v1",
              "a producer's prefix stands before the format's name");
      Assert (GI.Definition ("folder") = "", "a file's icon is not a toolbar glyph");
      Tris.Clear;
      GI.Draw (Tris, 100, 100, GI.Menu, 90, 0, 28);
      Assert (Tris.Is_Empty, "a glyph that would leave the frame is not drawn");
   end Test_Glyphs;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Icons_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.File_Icons;
