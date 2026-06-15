using UnityEngine;

[RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
public class ProceduralCubeMetasegment_21 : MonoBehaviour
{
    [Header("Shader & Material")]
    public Shader metaballShader;
    public Material metaballMaterial;

    [Header("3D Grid Layout")]
    public int gridWidth = 5;
    public int gridHeight = 3; // <-- Added Y-axis support
    public int gridLength = 5;
    public float spacing = 4.5f;

    [Header("Per-Element Coordinates")]
    [Tooltip("Individual start positions for every element in the 3D grid.")]
    public Vector3[] startCoordinates;
    [Tooltip("Individual end positions for every element in the 3D grid.")]
    public Vector3[] endCoordinates;

    [Header("Visual Configurations")]
    [ColorUsage(true, true)] public Color metaballColor = new Color(1.0f, 0.6f, 0.0f, 1.0f); 
    [Range(0.01f, 0.5f)] public float baseLineRadius = 0.5f;   

    [Header("Wireframe Settings")]
    public bool showWireframe = true; 
    [ColorUsage(true, true)] public Color wireframeColor = new Color(1.0f, 1.0f, 1.0f, 0.3f); 
    [Range(0.001f, 0.02f)] public float wireframeThickness = 0.003f;

    private Mesh combinedMetacubeMesh;
    private Matrix4x4[] instancedMatrices;
    private RenderParams renderParams;
    private MaterialPropertyBlock propertyBlock;

    private Vector4[] colorArray;
    private float[] radiusArray;
    private Vector4[] wireColorArray;
    private float[] wireThicknessArray;

    private int lastWidth;
    private int lastHeight;
    private int lastLength;

    void Start()
    {
        if (metaballMaterial == null && metaballShader != null)
        {
            metaballMaterial = new Material(metaballShader);
        }
        else if (metaballMaterial == null)
        {
            metaballShader = Shader.Find("Custom/ProceduralCubeMetasegment15");
            if (metaballShader != null)
                metaballMaterial = new Material(metaballShader);
        }

        InitializeCoordinatesArrays();
        BuildCombinedMetacubeMesh();
        ConfigureRenderParameters();
    }

    void Update()
    {
        // Re-initialize structural arrays if any grid parameters change in the inspector
        if (gridWidth != lastWidth || gridHeight != lastHeight || gridLength != lastLength)
        {
            InitializeCoordinatesArrays();
        }

        BuildInstanceMatricesFromCoordinates();
        
        if (instancedMatrices == null || instancedMatrices.Length == 0 || metaballMaterial == null) 
            return;

        if (showWireframe)
        {
            metaballMaterial.EnableKeyword("SHOW_WIREFRAME");
            metaballMaterial.SetFloat("_ShowWireframe", 1f);
        }
        else
        {
            metaballMaterial.DisableKeyword("SHOW_WIREFRAME");
            metaballMaterial.SetFloat("_ShowWireframe", 0f);
        }

        UpdateMaterialProperties();
        Graphics.RenderMeshInstanced(renderParams, combinedMetacubeMesh, 0, instancedMatrices);
    }

    /// <summary>
    /// Initializes coordinates in a full 3D matrix space layout.
    /// </summary>
    void InitializeCoordinatesArrays()
    {
        int count = gridWidth * gridHeight * gridLength;
        if (count > 1023) count = 1023; // Unity's standard instancing buffer limit

        startCoordinates = new Vector3[count];
        endCoordinates = new Vector3[count];

        int index = 0;
        for (int y = 0; y < gridHeight; y++)
        {
            for (int z = 0; z < gridLength; z++)
            {
                for (int x = 0; x < gridWidth; x++)
                {
                    if (index >= count) break;

                    // Compute standard 3D space placement anchor node
                    Vector3 gridAnchor = new Vector3(x * spacing, y * spacing, z * spacing) + transform.position;

                    // Baseline setup default layout
                    startCoordinates[index] = gridAnchor;
                    endCoordinates[index] = gridAnchor + new Vector3(4.0f, 0.0f, 0.0f);

                    index++;
                }
            }
        }

        lastWidth = gridWidth;
        lastHeight = gridHeight;
        lastLength = gridLength;
    }

    /// <summary>
    /// Helper calculation method to update coordinates for an element at a given 3D grid cell.
    /// </summary>
    public void SetCylinderCoordinates3D(int x, int y, int z, Vector3 worldStart, Vector3 worldEnd)
    {
        // 3D Array flattening calculation formula
        int index = (y * gridLength * gridWidth) + (z * gridWidth) + x;
        
        if (index >= 0 && index < startCoordinates.Length)
        {
            startCoordinates[index] = worldStart;
            endCoordinates[index] = worldEnd;
        }
    }

    void BuildInstanceMatricesFromCoordinates()
    {
        int count = gridWidth * gridHeight * gridLength;
        if (count > 1023) count = 1023; 

        if (instancedMatrices == null || instancedMatrices.Length != count)
        {
            instancedMatrices = new Matrix4x4[count];
            colorArray = new Vector4[count];
            radiusArray = new float[count];
            wireColorArray = new Vector4[count];
            wireThicknessArray = new float[count];
        }

        float boxThickness = baseLineRadius * 2f;

        for (int i = 0; i < count; i++)
        {
            Vector3 pStart = startCoordinates[i];
            Vector3 pEnd = endCoordinates[i];

            Vector3 directionVec = pEnd - pStart;
            float segmentLength = directionVec.magnitude;

            if (segmentLength < 0.001f)
            {
                segmentLength = 0.001f;
                directionVec = Vector3.right * 0.001f;
            }

            Vector3 middlePosition = pStart + (directionVec * 0.5f);
            Quaternion lookRotation = Quaternion.FromToRotation(Vector3.right, directionVec.normalized);
            Vector3 instanceScale = new Vector3(segmentLength, boxThickness, boxThickness);

            instancedMatrices[i] = Matrix4x4.TRS(middlePosition, lookRotation, instanceScale);
        }
    }

    void BuildCombinedMetacubeMesh()
    {
        float size = 0.5f; 
        Vector3[] vertices = new Vector3[24];
        int[] indices = new int[36];

        vertices[0] = new Vector3(-size, -size,  size); vertices[1] = new Vector3( size, -size,  size);
        vertices[2] = new Vector3( size,  size,  size); vertices[3] = new Vector3(-size,  size,  size);
        vertices[4] = new Vector3( size, -size, -size); vertices[5] = new Vector3(-size, -size, -size);
        vertices[6] = new Vector3(-size,  size, -size); vertices[7] = new Vector3( size,  size, -size);
        vertices[8] = new Vector3(-size, -size, -size); vertices[9] = new Vector3(-size, -size,  size);
        vertices[10] = new Vector3(-size,  size,  size); vertices[11] = new Vector3(-size,  size, -size);
        vertices[12] = new Vector3( size, -size,  size); vertices[13] = new Vector3( size, -size, -size);
        vertices[14] = new Vector3( size,  size, -size); vertices[15] = new Vector3( size,  size,  size);
        vertices[16] = new Vector3(-size,  size,  size); vertices[17] = new Vector3( size,  size,  size);
        vertices[18] = new Vector3( size,  size, -size); vertices[19] = new Vector3(-size,  size, -size);
        vertices[20] = new Vector3(-size, -size, -size); vertices[21] = new Vector3( size, -size, -size);
        vertices[22] = new Vector3( size, -size,  size); vertices[23] = new Vector3(-size, -size,  size);

        int triIdx = 0;
        for (int i = 0; i < 24; i += 4)
        {
            indices[triIdx + 0] = i + 0; indices[triIdx + 1] = i + 2; indices[triIdx + 2] = i + 1;
            indices[triIdx + 3] = i + 0; indices[triIdx + 4] = i + 3; indices[triIdx + 5] = i + 2;
            triIdx += 6;
        }

        combinedMetacubeMesh = new Mesh();
        combinedMetacubeMesh.vertices = vertices;
        combinedMetacubeMesh.triangles = indices;
        combinedMetacubeMesh.RecalculateBounds();
    }

    void ConfigureRenderParameters()
    {
        Bounds cullingBounds = new Bounds(Vector3.zero, new Vector3(4000f, 4000f, 4000f));
        propertyBlock = new MaterialPropertyBlock();

        renderParams = new RenderParams(metaballMaterial)
        {
            receiveShadows = false,
            shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off,
            worldBounds = cullingBounds,
            matProps = propertyBlock
        };
    }

    void UpdateMaterialProperties()
    {
        int count = instancedMatrices.Length;

        for (int i = 0; i < count; i++)
        {
            colorArray[i] = metaballColor;
            radiusArray[i] = 0.5f; 
            wireColorArray[i] = wireframeColor;
            wireThicknessArray[i] = wireframeThickness;
        }

        propertyBlock.SetVectorArray("_Color", colorArray);
        propertyBlock.SetFloatArray("_LineRadius", radiusArray);
        propertyBlock.SetVectorArray("_WireColor", wireColorArray);
        propertyBlock.SetFloatArray("_WireThickness", wireThicknessArray);
    }
}