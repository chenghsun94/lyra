// A one-expression delay on an equal-width parallel path delays each aligned
// source/destination bit by the same amount (LRM 30.4.2, 30.4.5, 30.5.1).
module Buffer(input wire [3:0] a, output wire [3:0] y);
  assign y = a;
  specify
    (a => y) = 4;
  endspecify
endmodule

module Top;
  logic [3:0] a;
  wire [3:0] y;
  bit saw_a;
  bit saw_b;

  Buffer b(.a(a), .y(y));

  always @(y) begin
    if ($time == 14) begin
      if (y !== 4'b1010) $fatal(1, "y at 14 was %b, expected 1010", y);
      saw_a = 1'b1;
    end
    if ($time == 24) begin
      if (y !== 4'b0101) $fatal(1, "y at 24 was %b, expected 0101", y);
      saw_b = 1'b1;
    end
  end

  initial begin
    a = 4'b0000;
    #10 a = 4'b1010;
    #10 a = 4'b0101;
    #5;
    if (!saw_a || !saw_b) $fatal(1, "missing vector output transition");
    $display("All checks passed");
  end
endmodule
