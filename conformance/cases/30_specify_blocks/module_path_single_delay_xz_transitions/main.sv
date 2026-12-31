// A one-expression module path delay applies equally to every transition;
// exercise the X and Z edges and assert their output event times (LRM 30.5.1,
// Table 30-2).
module Buffer(input wire a, output wire y);
  assign y = a;
  specify
    (a => y) = 3;
  endspecify
endmodule

module Top;
  logic a;
  wire y;
  bit saw_x;
  bit saw_z;
  bit saw_one;

  Buffer b(.a(a), .y(y));

  always @(y) begin
    if ($time == 13) begin
      if (y !== 1'bx) $fatal(1, "y at 13 was %b, expected x", y);
      saw_x = 1'b1;
    end
    if ($time == 23) begin
      if (y !== 1'bz) $fatal(1, "y at 23 was %b, expected z", y);
      saw_z = 1'b1;
    end
    if ($time == 33) begin
      if (y !== 1'b1) $fatal(1, "y at 33 was %b, expected 1", y);
      saw_one = 1'b1;
    end
  end

  initial begin
    a = 1'b0;
    #10 a = 1'bx;
    #10 a = 1'bz;
    #10 a = 1'b1;
    #4;
    if (!saw_x || !saw_z || !saw_one)
      $fatal(1, "missing delayed X/Z/1 transition: %b%b%b", saw_x, saw_z, saw_one);
    $display("All checks passed");
  end
endmodule
