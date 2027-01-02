with Guikit.Text_Lines;

package Guikit.Markdown is
   --  A Markdown text as it is meant to be read: headings large, lists set in,
   --  code on a ground of its own, tables in columns, and none of the marks that
   --  say so.
   --
   --  Markdownlib reads the text; this lays it out as lines in a fixed-width
   --  face, each with the style Guikit.Text_Preview draws it in. The lines are
   --  text like any other, so what searches, selects and copies them needs to
   --  know nothing of Markdown.

   --  Whether a file is Markdown by its name.
   --
   --  @param File_Name The file's name; a path will do.
   --  @return Whether it is.
   function Is_Markdown (File_Name : String) return Boolean;

   --  Lay a Markdown text out. Each line notes the source's line it was made
   --  of (Guikit.Text_Lines.Source_Of). Properties at the text's start,
   --  between two rows of dashes, are shown as code. A picture that is a file
   --  (File_Of) has a line of its own, outside a table; any other is shown as
   --  the words that say what it is of.
   --
   --  @param Source The text as it is in the file.
   --  @return Its lines; empty when there is nothing to show, or when it is
   --    no valid UTF-8 or nested past reason, and so is best shown as it is.
   function Formatted (Source : Guikit.Text_Lines.List) return Guikit.Text_Lines.List;

   --  The file a link or a picture in a text names. Nothing is asked of the
   --  file system.
   --
   --  @param Destination Where it leads, as the text has it.
   --  @return The file's path with its percent signs decoded, from the text's
   --    own folder unless it begins with a slash; "" for a place in the text
   --    itself, on the web, or on another host.
   function File_Of (Destination : String) return String;

   --  The place in a text a link leads to.
   --
   --  @param Destination Where it leads, as the text has it.
   --  @return What follows its number sign, decoded
   --    (Guikit.Text_Lines.Line_Called); "" without one.
   function Place_Of (Destination : String) return String;

end Guikit.Markdown;
