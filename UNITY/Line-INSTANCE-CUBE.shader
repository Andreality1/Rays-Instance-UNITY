Shader "Custom/Line-INSTANCE-CUBE"
{
    Properties
    {
        _LineColor ("Metasegment Color", Color) = (1.0, 0.6, 0.0, 1.0) // Neon Amber
        _LineRadius ("Segment Radius", Range(0.01, 1.0)) = 0.1
        _LengthPadding ("Length Padding", Range(0.0, 1.0)) = 0.1
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        LOD 100

        Pass
        {
            Cull Back
            CGPROGRAM
            #pragma target 5.0
            
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_instancing
     
            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;   // Line segment direction vector
                float2 uv     : TEXCOORD0;  // x = local width sign (-1 or 1), y = local height sign (-1 or 1)
                float2 uv2    : TEXCOORD1;  // x = local length sign (-1 or 1)
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2f
            {
                float4 vertex   : SV_POSITION;
                float3 localPos : TEXCOORD0; // Track ray positions inside object local space
                float3 viewDir  : TEXCOORD1; // Direction of ray from camera view
            };

            float4 _LineColor;
            float _LineRadius;
            float _LengthPadding;

            // Signed Distance Function for a Capsule / Line Segment
            float sdCapsule(float3 p, float3 a, float3 b, float r)
            {
                float3 pa = p - a, ba = b - a;
                float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
                return length(pa - ba * h) - r;
            }

            // Define scene map bounded inside our container dimensions
            float map(float3 p)
            {
                // Hardcoded boundaries matching baseline C# length offsets (-2.25 to 2.25)
                float3 pA = float3(-2.25, p.y, 0.0);
                float3 pB = float3( 2.25, p.y, 0.0);

                return sdCapsule(p, pA, pB, _LineRadius);
            }

            // Calculate normals for spatial lighting
            float3 getNormal(float3 p)
            {
                float2 e = float2(0.001, 0.0);
                return normalize(float3(
                    map(p + e.xyy) - map(p - e.xyy),
                    map(p + e.yxy) - map(p - e.yxy),
                    map(p + e.yyx) - map(p - e.yyx) 
                ));
            }

            v2f vert (appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);

                float3 baselinePoint = v.vertex.xyz;
                float3 dynamicSegmentDir = normalize(v.normal);

                // Compute perpendicular coordinate systems to expand the vertex points outwards
                float3 localUp = float3(0.0f, 1.0f, 0.0f);
                float3 localPerpendicular = cross(dynamicSegmentDir, localUp);
                if (length(localPerpendicular) < 0.001f)
                {
                    localUp = float3(0.0f, 0.0f, 1.0f);
                    localPerpendicular = cross(dynamicSegmentDir, localUp);
                }
                localPerpendicular = normalize(localPerpendicular);

                // Calculate multi-directional expansion sizes based on properties
                // Add padding to ensure the bounding box completely encapsulates the rounded capsule ends
                float thicknessExpansion = _LineRadius + 0.05f;
                float lengthExpansion = _LengthPadding + _LineRadius;

                // 1. Extend length along the raw line vector direction (X axis tracking)
                float3 lengthOffset = dynamicSegmentDir * v.uv2.x * lengthExpansion;
                
                // 2. Extend width along the side perpendicular axis (Z axis tracking)
                float3 widthOffset = localPerpendicular * v.uv.x * thicknessExpansion;
                
                // 3. Extend height along the vertical up axis (Y axis tracking)
                float3 heightOffset = localUp * v.uv.y * thicknessExpansion;

                // Combine extensions into a 3D bounding box surrounding the capsule segment
                float3 finalPosition = baselinePoint + lengthOffset + widthOffset + heightOffset;

                o.localPos = finalPosition;
                
                // Track camera vector in local coordinates
                float3 objectSpaceCameraPos = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0f)).xyz;
                o.viewDir = normalize(o.localPos - objectSpaceCameraPos);

                o.vertex = UnityObjectToClipPos(float4(finalPosition, 1.0f));
                return o;
            }

            fixed4 frag (v2f i) : SV_Target
            {
                float3 rayOrigin = i.localPos;
                float3 rayDir = normalize(i.viewDir);

                float t = 0.0;
                float maxDistance = 5.0; 
                bool hit = false;
                float3 p = rayOrigin;

                // Raymarch inside the individual box volumes
                for (int step = 0; step < 48; step++)
                {
                    p = rayOrigin + rayDir * t;
                    float d = map(p);
                    
                    if (d < 0.001) // Surface intersection found!
                    {
                        hit = true;
                        break;
                    }
                    
                    t += d;
                    if (t > maxDistance) break;
                }

                if (hit)
                {
                    // Compute clean 3D volume lighting calculations
                    float3 normal = getNormal(p);
                    float3 lightDir = normalize(float3(0.5, 1.0, -0.3));
                    float diffuse = max(0.2, dot(normal, lightDir)); // Simple ambient base floor
                    
                    return _LineColor * diffuse;
                }

                // If the ray misses the inner metasegment capsule, discard the pixel completely
                discard;
                return 0;
            }
            ENDCG
        }
    }
}